<?php

namespace App\Services\Telegram;

use Illuminate\Http\Client\PendingRequest;
use Illuminate\Support\Facades\Http;
use RuntimeException;

/** Minimal Telegram Bot API client. */
class TelegramBot
{
    public function isConfigured(): bool
    {
        return filled(config('services.telegram.bot_token'))
            && filled(config('services.telegram.bot_username'));
    }

    public function username(): string
    {
        return ltrim((string) config('services.telegram.bot_username'), '@');
    }

    /** Link that opens the bot in Telegram and sends "/start {payload}". */
    public function startLink(string $payload): string
    {
        return 'https://t.me/'.$this->username().'?start='.$payload;
    }

    /** Sends a message, optionally with one button that opens $buttonUrl. */
    public function sendMessage(int|string $chatId, string $text, ?string $buttonText = null, ?string $buttonUrl = null): void
    {
        $this->send($chatId, $text, $buttonText !== null && $buttonUrl !== null
            ? ['inline_keyboard' => [[['text' => $buttonText, 'url' => $buttonUrl]]]]
            : null);
    }

    /** Shows a "share my phone number" button under the message. */
    public function askForContact(int|string $chatId, string $text, string $buttonText): void
    {
        $this->send($chatId, $text, [
            'keyboard' => [[['text' => $buttonText, 'request_contact' => true]]],
            'resize_keyboard' => true,
            'one_time_keyboard' => true,
        ]);
    }

    /** Sends a message and hides any reply keyboard. */
    public function sendAndHideKeyboard(int|string $chatId, string $text): void
    {
        $this->send($chatId, $text, ['remove_keyboard' => true]);
    }

    /** @param  array<string, mixed>|null  $replyMarkup */
    private function send(int|string $chatId, string $text, ?array $replyMarkup): void
    {
        $params = ['chat_id' => $chatId, 'text' => $text];
        if ($replyMarkup !== null) {
            $params['reply_markup'] = $replyMarkup;
        }

        $this->call('sendMessage', $params);
    }

    /** @return list<array<string, mixed>> */
    public function getUpdates(?int $offset, int $timeout = 25): array
    {
        return $this->call('getUpdates', array_filter([
            'offset' => $offset,
            'timeout' => $timeout,
            'allowed_updates' => ['message'],
        ], fn ($v) => $v !== null), $timeout + 10);
    }

    public function setWebhook(string $url, string $secret): void
    {
        $this->call('setWebhook', [
            'url' => $url,
            'secret_token' => $secret,
            'allowed_updates' => ['message'],
        ]);
    }

    public function deleteWebhook(): void
    {
        $this->call('deleteWebhook');
    }

    /** @param  array<string, mixed>  $params */
    private function call(string $method, array $params = [], int $timeout = 15): mixed
    {
        $response = $this->http()->timeout($timeout)->post($method, $params);

        if (! $response->successful() || ! $response->json('ok')) {
            throw new RuntimeException(sprintf(
                'Telegram %s failed: %s',
                $method,
                $response->json('description') ?? $response->status(),
            ));
        }

        return $response->json('result');
    }

    private function http(): PendingRequest
    {
        $token = config('services.telegram.bot_token');

        if (blank($token)) {
            throw new RuntimeException('TELEGRAM_BOT_TOKEN is not set.');
        }

        return Http::baseUrl("https://api.telegram.org/bot{$token}/")->acceptJson();
    }
}
