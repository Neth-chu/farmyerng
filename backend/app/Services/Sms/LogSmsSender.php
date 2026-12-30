<?php

namespace App\Services\Sms;

use Illuminate\Support\Facades\Log;

/**
 * Writes messages to the application log instead of sending them. Used until
 * an SMS provider is chosen; replace the binding in AppServiceProvider.
 */
class LogSmsSender implements SmsSender
{
    public function send(string $phone, string $message): void
    {
        Log::info('SMS not sent (no provider configured)', ['to' => $phone, 'message' => $message]);
    }
}
