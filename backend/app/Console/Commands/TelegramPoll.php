<?php

namespace App\Console\Commands;

use App\Services\Telegram\TelegramAuthService;
use App\Services\Telegram\TelegramBot;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Throwable;

#[Signature('telegram:poll {--once : Handle one batch of updates and stop}')]
#[Description('Receive Telegram bot messages without a webhook (for local development)')]
class TelegramPoll extends Command
{
    public function handle(TelegramBot $bot, TelegramAuthService $telegram): int
    {
        if (! $bot->isConfigured()) {
            $this->error('Set TELEGRAM_BOT_TOKEN and TELEGRAM_BOT_USERNAME in .env first.');

            return self::FAILURE;
        }

        // getUpdates does not work while a webhook is set.
        $bot->deleteWebhook();
        $this->info('Listening for messages to @'.$bot->username().'. Press Ctrl+C to stop.');

        $offset = null;
        do {
            try {
                $updates = $bot->getUpdates($offset, $this->option('once') ? 0 : 25);
            } catch (Throwable $e) {
                $this->warn($e->getMessage());
                sleep(3);

                continue;
            }

            foreach ($updates as $update) {
                $offset = $update['update_id'] + 1;
                $telegram->handleUpdate($update);
                $this->line('Handled update '.$update['update_id']);
            }
        } while (! $this->option('once'));

        return self::SUCCESS;
    }
}
