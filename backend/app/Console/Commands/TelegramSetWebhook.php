<?php

namespace App\Console\Commands;

use App\Services\Telegram\TelegramBot;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

#[Signature('telegram:webhook {--url= : Public HTTPS base URL (defaults to APP_URL)}')]
#[Description('Point the Telegram bot at this server (run once after deploying)')]
class TelegramSetWebhook extends Command
{
    public function handle(TelegramBot $bot): int
    {
        $secret = (string) config('services.telegram.webhook_secret');

        if (! $bot->isConfigured() || $secret === '') {
            $this->error('Set TELEGRAM_BOT_TOKEN, TELEGRAM_BOT_USERNAME and TELEGRAM_WEBHOOK_SECRET first.');

            return self::FAILURE;
        }

        $base = rtrim($this->option('url') ?: config('app.url'), '/');
        if (! str_starts_with($base, 'https://')) {
            $this->error('Telegram needs an HTTPS URL. Pass --url=https://your-app.up.railway.app');

            return self::FAILURE;
        }

        $url = $base.'/api/v1/telegram/webhook';
        $bot->setWebhook($url, $secret);
        $this->info("Webhook set to {$url}");

        return self::SUCCESS;
    }
}
