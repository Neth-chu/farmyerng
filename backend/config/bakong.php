<?php

// Bakong KHQR, made here and checked with the National Bank of Cambodia's Open
// API. It does not need PayWay. The live API moves real money.
return [
    // Off hides Bakong KHQR at checkout. Payments already started are still checked.
    'offered' => (bool) env('BAKONG_ENABLED', false),
    'base_url' => env('BAKONG_BASE_URL', 'https://sit-api-bakong.nbc.gov.kh/v1'),
    'token' => env('BAKONG_TOKEN', ''),
    'account_id' => env('BAKONG_ACCOUNT_ID', ''),
    'merchant_id' => env('BAKONG_MERCHANT_ID', ''),
    'merchant_name' => env('BAKONG_MERCHANT_NAME', 'FarmYerng'),
    'merchant_city' => env('BAKONG_MERCHANT_CITY', 'Phnom Penh'),
    'merchant_category' => env('BAKONG_MERCHANT_CATEGORY', '5999'),
    'acquiring_bank' => env('BAKONG_ACQUIRING_BANK', 'Bakong'),
];
