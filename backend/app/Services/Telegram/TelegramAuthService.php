<?php

namespace App\Services\Telegram;

use App\Models\TelegramLogin;
use App\Models\User;
use App\Services\AuthService;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Throwable;

/**
 * "Continue with Telegram" for the mobile app.
 *
 * 1. The app calls start() and opens the returned t.me link.
 * 2. The person taps Start; Telegram delivers "/start {code}" to the bot
 *    (webhook or `php artisan telegram:poll`), which calls handleUpdate().
 * 3. The app polls with its secret poll token and receives a Sanctum token.
 *
 * Telegram vouches for the sender of a bot message, so the user's Telegram
 * id comes from Telegram itself, never from the app.
 */
class TelegramAuthService
{
    public function __construct(
        private readonly TelegramBot $bot,
        private readonly AuthService $auth,
        private readonly TelegramPhoneCodeService $phoneCodes,
    ) {}

    /** @return array{login: TelegramLogin, poll_token: string, bot_url: string} */
    public function start(?string $deviceName = null): array
    {
        TelegramLogin::where('expires_at', '<', now()->subDay())->delete();

        $pollToken = Str::random(48);
        $login = TelegramLogin::create([
            'code' => Str::random(32),
            'poll_token_hash' => hash('sha256', $pollToken),
            'device_name' => $deviceName,
            'expires_at' => now()->addMinutes(config('services.telegram.login_ttl')),
        ]);

        return [
            'login' => $login,
            'poll_token' => $pollToken,
            'bot_url' => $this->bot->startLink($login->code),
        ];
    }

    /** Handles one Telegram update; anything but a private /start is ignored. */
    public function handleUpdate(array $update): void
    {
        $message = $update['message'] ?? null;
        $from = $message['from'] ?? null;
        $text = trim((string) ($message['text'] ?? ''));

        if (! $from || ($from['is_bot'] ?? false) || ($message['chat']['type'] ?? '') !== 'private') {
            return;
        }

        // Farmer phone codes ("Get code on Telegram") have their own flow.
        if ($this->phoneCodes->handles($message)) {
            $this->phoneCodes->handle($message);

            return;
        }

        if (! preg_match('/^\/start(?:@\w+)?(?:\s+(\S+))?$/', $text, $m)) {
            return;
        }

        $chatId = $message['chat']['id'];
        $code = $m[1] ?? null;

        if ($code === null) {
            $this->reply($chatId, 'Welcome to FarmYerng! Open the FarmYerng app and tap "Telegram" to sign in.');

            return;
        }

        $user = $this->confirm($code, $from);

        if (! $user) {
            $this->reply($chatId, 'This sign-in link has expired or was already used. Go back to the FarmYerng app and try again.');

            return;
        }

        $this->reply(
            $chatId,
            "You're signed in to FarmYerng as {$user->name}. Tap the button below to go back to the app.",
            withAppButton: true,
        );
    }

    /**
     * @return array{status: 'pending'}|array{status: 'expired'}|array{status: 'invalid'}|array{status: 'completed', user: User, token: string, is_new_user: bool}
     */
    public function poll(string $code, string $pollToken): array
    {
        $login = TelegramLogin::where('code', $code)->first();

        if (! $login || ! $login->matchesPollToken($pollToken)) {
            return ['status' => 'invalid'];
        }

        if (! $login->isCompleted()) {
            return $login->isExpired() ? ['status' => 'expired'] : ['status' => 'pending'];
        }

        // One-time: the row is gone once the token is handed out.
        return DB::transaction(function () use ($login) {
            $locked = TelegramLogin::whereKey($login->id)->lockForUpdate()->first();
            if (! $locked) {
                return ['status' => 'invalid'];
            }
            $locked->delete();

            return [
                'status' => 'completed',
                'user' => $locked->user,
                'token' => $this->auth->issueToken($locked->user, $locked->device_name ?: 'telegram'),
                'is_new_user' => $locked->is_new_user,
            ];
        });
    }

    /**
     * Links the pending sign-in to the Telegram user; null if the code is
     * unknown, expired or already used.
     *
     * @param  array<string, mixed>  $from
     */
    private function confirm(string $code, array $from): ?User
    {
        $login = TelegramLogin::pending()->where('code', $code)->first();

        if (! $login) {
            return null;
        }

        return DB::transaction(function () use ($login, $from) {
            $user = User::firstOrNew(['telegram_id' => $from['id']]);
            $isNew = ! $user->exists;

            if ($isNew) {
                $user->name = $this->displayName($from);
            }
            $user->telegram_username = $from['username'] ?? null;
            $user->save();

            $login->update([
                'user_id' => $user->id,
                'is_new_user' => $isNew,
                'completed_at' => now(),
            ]);

            return $user;
        });
    }

    /** @param  array<string, mixed>  $from */
    private function displayName(array $from): string
    {
        $name = trim(($from['first_name'] ?? '').' '.($from['last_name'] ?? ''));

        return Str::limit($name ?: ($from['username'] ?? 'Telegram user'), 255, '');
    }

    private function reply(int|string $chatId, string $text, bool $withAppButton = false): void
    {
        try {
            if ($withAppButton) {
                try {
                    $this->bot->sendMessage($chatId, $text, 'Open FarmYerng', $this->appReturnUrl());

                    return;
                } catch (Throwable $e) {
                    // Telegram refuses button links it cannot open (e.g. localhost);
                    // the plain message below still tells the person what to do.
                    Log::warning('Telegram app button rejected', ['error' => $e->getMessage()]);
                }
            }

            $this->bot->sendMessage($chatId, $text);
        } catch (Throwable $e) {
            // The sign-in itself already succeeded; a lost reply is not fatal.
            Log::warning('Telegram reply failed', ['error' => $e->getMessage()]);
        }
    }

    private function appReturnUrl(): string
    {
        return config('services.telegram.app_return_url') ?: route('telegram.return');
    }
}
