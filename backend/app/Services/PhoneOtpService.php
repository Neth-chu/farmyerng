<?php

namespace App\Services;

use App\Exceptions\AuthFlowException;
use App\Models\PhoneOtp;
use App\Models\User;
use App\Services\Sms\SmsSender;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Six-digit SMS codes, with the same rules as email codes (see
 * EmailOtpService): random, stored as a keyed hash, auth.otp.ttl minutes,
 * auth.otp.max_attempts wrong guesses, newest code only.
 */
class PhoneOtpService
{
    public function __construct(private readonly SmsSender $sms) {}

    /** Seconds until another code may be sent to this number (0 = now). */
    public function secondsUntilResend(string $phone, string $purpose): int
    {
        $last = PhoneOtp::for($phone, $purpose)->first();
        if (! $last) {
            return 0;
        }

        $readyAt = $last->created_at->copy()->addSeconds(config('auth.otp.resend_after'));

        return max(0, (int) ceil(now()->diffInSeconds($readyAt, false)));
    }

    /**
     * Texts a fresh code to the user's phone.
     *
     * @throws AuthFlowException when a code was sent too recently
     */
    public function send(User $user, string $purpose): void
    {
        $code = $this->issue($user, $purpose);
        $minutes = config('auth.otp.ttl');

        $this->sms->send($user->phone, "Your FarmYerng code is {$code}. It expires in {$minutes} minutes. Never share it.");
    }

    /**
     * Makes a fresh code (older ones stop working) and returns it, for the
     * caller to deliver: by SMS, or by the Telegram bot once the person has
     * shared this number from their own Telegram account.
     *
     * @param  bool  $ignoreCooldown  for deliveries that cost nothing and are
     *                                already limited elsewhere (Telegram)
     *
     * @throws AuthFlowException when a code was made too recently
     */
    public function issue(User $user, string $purpose, bool $ignoreCooldown = false): string
    {
        $wait = $ignoreCooldown ? 0 : $this->secondsUntilResend($user->phone, $purpose);
        if ($wait > 0) {
            throw new AuthFlowException(
                "Please wait {$wait} seconds before requesting a new code.",
                'otp_resend_too_soon',
                429,
                ['retry_after' => $wait],
            );
        }

        $code = str_pad((string) random_int(0, 999_999), 6, '0', STR_PAD_LEFT);
        $minutes = config('auth.otp.ttl');

        DB::transaction(function () use ($user, $purpose, $code, $minutes) {
            PhoneOtp::where('phone', $user->phone)->where('purpose', $purpose)
                ->whereNull('used_at')->update(['used_at' => now()]);

            PhoneOtp::create([
                'user_id' => $user->id,
                'phone' => $user->phone,
                'otp_hash' => $this->hash($code),
                'purpose' => $purpose,
                'expires_at' => now()->addMinutes($minutes),
            ]);
        });

        return $code;
    }

    /**
     * Checks a code and marks it verified.
     *
     * @throws AuthFlowException when the code is wrong, expired or locked
     */
    public function verify(string $phone, string $purpose, string $code): PhoneOtp
    {
        $otp = PhoneOtp::for($phone, $purpose)->whereNull('used_at')->whereNull('verified_at')->first();
        $max = config('auth.otp.max_attempts');

        if (! $otp) {
            throw new AuthFlowException('This code is not valid. Request a new one.', 'otp_invalid');
        }
        if ($otp->attempts >= $max) {
            throw new AuthFlowException('Too many wrong codes. Request a new one.', 'otp_locked', 429);
        }
        if ($otp->isExpired()) {
            throw new AuthFlowException('This code has expired. Request a new one.', 'otp_expired', 410);
        }

        if (! hash_equals($otp->otp_hash, $this->hash($code))) {
            PhoneOtp::whereKey($otp->id)->increment('attempts');
            $left = max(0, $max - (int) PhoneOtp::whereKey($otp->id)->value('attempts'));

            throw new AuthFlowException(
                $left > 0
                    ? "Incorrect code. {$left} ".Str::plural('attempt', $left).' left.'
                    : 'Too many wrong codes. Request a new one.',
                $left > 0 ? 'otp_incorrect' : 'otp_locked',
                $left > 0 ? 422 : 429,
                ['attempts_left' => $left],
            );
        }

        $claimed = PhoneOtp::whereKey($otp->id)->whereNull('verified_at')->whereNull('used_at')
            ->where('attempts', '<', $max)->update(['verified_at' => now(), 'used_at' => now()]);
        if ($claimed === 0) {
            throw new AuthFlowException('This code is not valid. Request a new one.', 'otp_invalid');
        }

        return $otp->refresh();
    }

    private function hash(string $value): string
    {
        return hash_hmac('sha256', $value, (string) config('app.key'));
    }
}
