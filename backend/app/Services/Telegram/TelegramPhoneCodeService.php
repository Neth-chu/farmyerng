<?php

namespace App\Services\Telegram;

use App\Models\PhoneOtp;
use App\Models\User;
use App\Services\PhoneOtpService;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Throwable;

/**
 * Farmer phone codes delivered by the FarmYerng Telegram bot instead of SMS.
 *
 * 1. The app asks for link() and opens it: Telegram sends "/start v_{token}".
 * 2. The bot asks the farmer to share the phone number of their Telegram
 *    account (a button; Telegram attaches the number it has verified).
 * 3. If that number is the one they signed up with, the bot sends the code,
 *    which the farmer types into the app as usual.
 *
 * Sharing the contact proves the number like an SMS would: Telegram only
 * shares a person's own, verified number.
 */
class TelegramPhoneCodeService
{
    private const PREFIX = 'v_';

    /** Minutes a link and a shared-number request stay open. */
    private const TTL = 10;

    public function __construct(
        private readonly TelegramBot $bot,
        private readonly PhoneOtpService $phoneOtps,
    ) {}

    public function isAvailable(): bool
    {
        return $this->bot->isConfigured();
    }

    /** A one-time t.me link for getting this number's code on Telegram. */
    public function link(string $phone): string
    {
        $token = Str::random(40);
        Cache::put($this->linkKey($token), $phone, now()->addMinutes(self::TTL));

        return $this->bot->startLink(self::PREFIX.$token);
    }

    /** Whether this bot message belongs to the phone-code flow. */
    public function handles(array $message): bool
    {
        if (isset($message['contact'])) {
            return true;
        }

        return (bool) preg_match('/^\/start(?:@\w+)?\s+'.self::PREFIX.'/', trim((string) ($message['text'] ?? '')));
    }

    public function handle(array $message): void
    {
        $chatId = $message['chat']['id'];
        $fromId = $message['from']['id'];

        if (isset($message['contact'])) {
            $this->receiveContact($chatId, $fromId, $message['contact']);

            return;
        }

        preg_match('/\s'.self::PREFIX.'(\S+)$/', trim((string) $message['text']), $m);
        $phone = Cache::pull($this->linkKey($m[1] ?? ''));

        if (! is_string($phone)) {
            $this->say($chatId, 'This link has expired. Go back to the FarmYerng app and tap "Get code on Telegram" again.');

            return;
        }

        Cache::put($this->chatKey($fromId), $phone, now()->addMinutes(self::TTL));

        try {
            $this->bot->askForContact(
                $chatId,
                'To get your FarmYerng code, tap the button below to share the phone number of this Telegram account.',
                'Share my phone number',
            );
        } catch (Throwable $e) {
            Log::warning('Telegram contact request failed', ['error' => $e->getMessage()]);
        }
    }

    /** @param  array<string, mixed>  $contact */
    private function receiveContact(int|string $chatId, int|string $fromId, array $contact): void
    {
        $expected = Cache::get($this->chatKey($fromId));

        if (! is_string($expected)) {
            $this->say($chatId, 'Open the FarmYerng app and tap "Get code on Telegram" first.');

            return;
        }

        // Only the person's own contact carries their Telegram id.
        if ((string) ($contact['user_id'] ?? '') !== (string) $fromId) {
            $this->say($chatId, 'Please share your own number with the "Share my phone number" button.');

            return;
        }

        $shared = '+'.preg_replace('/\D/', '', (string) ($contact['phone_number'] ?? ''));
        if ($shared !== $expected) {
            Cache::forget($this->chatKey($fromId));
            $this->say(
                $chatId,
                'This Telegram account uses a number ending in '.substr($shared, -3)
                .', but you signed up with a number ending in '.substr($expected, -3)
                .'. Sign up with your Telegram number, or ask for the code by SMS.',
            );

            return;
        }

        Cache::forget($this->chatKey($fromId));
        $user = User::where('phone', $expected)->whereNull('phone_verified_at')->first();

        if (! $user) {
            $this->say($chatId, 'This number is already verified. Sign in in the FarmYerng app.');

            return;
        }

        $code = $this->phoneOtps->issue($user, PhoneOtp::VERIFY_PHONE, ignoreCooldown: true);
        $minutes = config('auth.otp.ttl');
        $this->say($chatId, "Your FarmYerng code is {$code}. It expires in {$minutes} minutes. Never share it.");
    }

    private function say(int|string $chatId, string $text): void
    {
        try {
            $this->bot->sendAndHideKeyboard($chatId, $text);
        } catch (Throwable $e) {
            Log::warning('Telegram reply failed', ['error' => $e->getMessage()]);
        }
    }

    private function linkKey(string $token): string
    {
        return 'telegram_phone_code:link:'.$token;
    }

    private function chatKey(int|string $telegramId): string
    {
        return 'telegram_phone_code:chat:'.$telegramId;
    }
}
