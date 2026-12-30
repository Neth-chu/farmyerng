<?php

namespace App\Services\Sms;

/** Sends a text message. Bound in AppServiceProvider. */
interface SmsSender
{
    /** @param  string  $phone  international format, e.g. +85512345678 */
    public function send(string $phone, string $message): void;
}
