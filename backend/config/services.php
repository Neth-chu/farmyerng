<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'google' => [
        // OAuth client ids whose Google ID tokens we accept (comma separated).
        // The app sends tokens issued to the Web client id (its serverClientId).
        'client_ids' => array_values(array_filter(array_map('trim', explode(',', (string) env('GOOGLE_CLIENT_IDS', ''))))),
    ],

    'telegram' => [
        // From @BotFather. Never commit the token.
        'bot_token' => env('TELEGRAM_BOT_TOKEN'),
        // Without the @, e.g. FarmYerngBot.
        'bot_username' => env('TELEGRAM_BOT_USERNAME'),
        // Any random string; Telegram sends it back on every webhook call.
        'webhook_secret' => env('TELEGRAM_WEBHOOK_SECRET'),
        // Minutes a sign-in link stays valid.
        'login_ttl' => (int) env('TELEGRAM_LOGIN_TTL', 10),
        // Page behind the bot's "Open FarmYerng" button; it hands off to the
        // app's farmyerng:// link. Must be reachable from the phone. Defaults
        // to APP_URL/telegram/return.
        'app_return_url' => env('TELEGRAM_APP_RETURN_URL'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

];
