<?php

return [
    'enabled' => (bool) env('PAYWAY_ENABLED', false),
    // A sample QR and a "mark as paid" button instead of PayWay. Works only with
    // APP_ENV=local and the sandbox URL; see PaywayService::testMode().
    'test_mode' => (bool) env('PAYWAY_TEST_MODE', false),
    'base_url' => env('PAYWAY_BASE_URL', 'https://checkout-sandbox.payway.com.kh'),
    'merchant_id' => env('PAYWAY_MERCHANT_ID', ''),
    'api_key' => env('PAYWAY_API_KEY', ''),
    'currency' => env('PAYWAY_CURRENCY', 'USD'),
    'callback_url' => env('PAYWAY_CALLBACK_URL', ''),
    'lifetime' => max(3, min(60, (int) env('PAYWAY_QR_LIFETIME', 6))),
    'qr_template' => env('PAYWAY_QR_IMAGE_TEMPLATE', 'template3_color'),
];
