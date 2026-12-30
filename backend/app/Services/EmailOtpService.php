<?php

namespace App\Services;

use App\Exceptions\AuthFlowException;
use App\Mail\OtpMail;
use App\Models\EmailOtp;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;

/**
 * Six-digit email codes. Codes are random_int()-generated, stored only as a
 * keyed hash, expire after auth.otp.ttl minutes and lock after
 * auth.otp.max_attempts wrong guesses. Sending a new code retires old ones.
 */
class EmailOtpService
{
    /** Seconds until another code may be sent to this address (0 = now). */
    public function secondsUntilResend(string $email, string $purpose): int
    {
        $last = EmailOtp::for($email, $purpose)->first();
        if (! $last) {
            return 0;
        }

        $readyAt = $last->created_at->copy()->addSeconds(config('auth.otp.resend_after'));

        return max(0, (int) ceil(now()->diffInSeconds($readyAt, false)));
    }

    /**
     * Emails a fresh code to the user.
     *
     * @throws AuthFlowException when a code was sent too recently
     */
    public function send(User $user, string $purpose): void
    {
        $wait = $this->secondsUntilResend($user->email, $purpose);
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
            // Only the newest code works.
            EmailOtp::where('email', $user->email)->where('purpose', $purpose)
                ->whereNull('used_at')->update(['used_at' => now()]);

            EmailOtp::create([
                'user_id' => $user->id,
                'email' => $user->email,
                'otp_hash' => $this->hash($code),
                'purpose' => $purpose,
                'expires_at' => now()->addMinutes($minutes),
            ]);
        });

        Mail::to($user->email)->send(new OtpMail($code, $purpose, $user->name, $minutes));
    }

    /**
     * Checks a code and marks it verified.
     *
     * @throws AuthFlowException when the code is wrong, expired or locked
     */
    public function verify(string $email, string $purpose, string $code): EmailOtp
    {
        $otp = EmailOtp::for($email, $purpose)->whereNull('used_at')->whereNull('verified_at')->first();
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
            // Atomic, so parallel guesses still count.
            EmailOtp::whereKey($otp->id)->increment('attempts');
            $left = max(0, $max - (int) EmailOtp::whereKey($otp->id)->value('attempts'));

            throw new AuthFlowException(
                $left > 0
                    ? "Incorrect code. {$left} ".Str::plural('attempt', $left).' left.'
                    : 'Too many wrong codes. Request a new one.',
                $left > 0 ? 'otp_incorrect' : 'otp_locked',
                $left > 0 ? 422 : 429,
                ['attempts_left' => $left],
            );
        }

        // Only one request can claim a code.
        $claimed = EmailOtp::whereKey($otp->id)->whereNull('verified_at')->whereNull('used_at')
            ->where('attempts', '<', $max)->update(['verified_at' => now()]);
        if ($claimed === 0) {
            throw new AuthFlowException('This code is not valid. Request a new one.', 'otp_invalid');
        }

        return $otp->refresh();
    }

    private function hash(string $value): string
    {
        // Keyed so a leaked table can't be brute-forced without APP_KEY.
        return hash_hmac('sha256', $value, (string) config('app.key'));
    }

    public function hashToken(string $token): string
    {
        return $this->hash($token);
    }
}
