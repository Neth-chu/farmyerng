<?php

return [

    // The CatalogSeeder's farms have no account behind them. false: customers
    // only see and buy what signed-up farmers upload.
    'show_samples' => (bool) env('CATALOG_SHOW_SAMPLES', false),

];
