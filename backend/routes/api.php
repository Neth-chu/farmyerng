<?php

use App\Http\Controllers\Api\V1\AdminCatalogController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CategoryController;
use App\Http\Controllers\Api\V1\EmailVerificationController;
use App\Http\Controllers\Api\V1\FarmerAuthController;
use App\Http\Controllers\Api\V1\FarmerController;
use App\Http\Controllers\Api\V1\FarmerDashboardController;
use App\Http\Controllers\Api\V1\FarmerProductController;
use App\Http\Controllers\Api\V1\GoogleAuthController;
use App\Http\Controllers\Api\V1\InvoiceController;
use App\Http\Controllers\Api\V1\OrderController;
use App\Http\Controllers\Api\V1\PasswordResetController;
use App\Http\Controllers\Api\V1\PaywayController;
use App\Http\Controllers\Api\V1\ProductController;
use App\Http\Controllers\Api\V1\ProductReviewController;
use App\Http\Controllers\Api\V1\TelegramAuthController;
use App\Http\Controllers\Api\V1\TelegramWebhookController;
use Illuminate\Support\Facades\Route;

/*
| All routes here are prefixed with /api (see bootstrap/app.php).
*/

Route::post('payway/callback', [PaywayController::class, 'callback'])->middleware('throttle:120,1');

Route::prefix('v1')->name('api.v1.')->group(function () {
    Route::get('payway/methods', [PaywayController::class, 'methods']);
    Route::get('payway/checkout/{payment}', [PaywayController::class, 'checkout'])->middleware(['signed:relative', 'throttle:30,1'])->name('payway.checkout');
    Route::middleware(['auth:sanctum', 'throttle:60,1'])->group(function () {
        Route::post('payway/payments', [PaywayController::class, 'store']);
        Route::get('payway/payments/{payment}', [PaywayController::class, 'show'])->whereNumber('payment');
        Route::post('payway/payments/{payment}/test-pay', [PaywayController::class, 'payTest'])->whereNumber('payment');
    });

    // Auth
    Route::prefix('auth')->name('auth.')->group(function () {
        Route::post('register', [AuthController::class, 'register'])->middleware('throttle:auth')->name('register');
        Route::post('login', [AuthController::class, 'login'])->middleware('throttle:auth')->name('login');

        // Farmers: phone number and password, verified by SMS code.
        Route::prefix('farmer')->name('farmer.')->controller(FarmerAuthController::class)->group(function () {
            Route::post('login', 'login')->middleware('throttle:auth')->name('login');
            Route::post('register', 'register')->middleware('throttle:auth')->name('register');
            Route::post('resend-otp', 'resend')->middleware('throttle:auth')->name('otp.resend');
            Route::post('telegram-code', 'telegramCode')->middleware('throttle:auth')->name('otp.telegram');
            Route::post('verify-otp', 'verify')->middleware('throttle:auth-codes')->name('otp.verify');
        });

        Route::post('google', GoogleAuthController::class)->middleware('throttle:auth-social')->name('google');

        // Email codes (6 digits, 5 minutes, 5 tries). Sending is also limited to one per minute per address.
        Route::middleware('throttle:auth')->group(function () {
            Route::post('send-otp', [EmailVerificationController::class, 'send'])->name('otp.send');
            Route::post('resend-otp', [EmailVerificationController::class, 'send'])->name('otp.resend');
            Route::post('forgot-password', [PasswordResetController::class, 'forgot'])->name('password.forgot');
        });
        Route::middleware('throttle:auth-codes')->group(function () {
            Route::post('verify-otp', [EmailVerificationController::class, 'verify'])->name('otp.verify');
            Route::post('verify-reset-otp', [PasswordResetController::class, 'verify'])->name('password.verify');
            Route::post('reset-password', [PasswordResetController::class, 'reset'])->name('password.reset');
        });

        // Sign in / sign up with Telegram: start, then poll until confirmed in the bot.
        Route::post('telegram', [TelegramAuthController::class, 'start'])->middleware('throttle:10,1')->name('telegram.start');
        Route::post('telegram/poll', [TelegramAuthController::class, 'poll'])->middleware('throttle:60,1')->name('telegram.poll');

        Route::middleware('auth:sanctum')->group(function () {
            Route::get('me', [AuthController::class, 'me'])->name('me');
            Route::post('logout', [AuthController::class, 'logout'])->name('logout');
        });
    });

    // Seller app (signed-in farmers)
    Route::prefix('farmer')->name('farmer.')->middleware('auth:sanctum')->group(function () {
        Route::get('dashboard', FarmerDashboardController::class)->name('dashboard');
        Route::get('products', [FarmerProductController::class, 'index'])->name('products.index');
        Route::post('products', [FarmerProductController::class, 'store'])->middleware('throttle:30,1')->name('products.store');
        Route::post('products/{product}', [FarmerProductController::class, 'edit'])->whereNumber('product')->middleware('throttle:30,1')->name('products.edit');
        Route::patch('products/{product}', [FarmerProductController::class, 'update'])->whereNumber('product')->name('products.update');
        Route::delete('products/{product}', [FarmerProductController::class, 'destroy'])->whereNumber('product')->name('products.destroy');
    });

    // Customer orders (signed in)
    Route::middleware('auth:sanctum')->prefix('orders')->name('orders.')->controller(OrderController::class)->group(function () {
        Route::get('/', 'index')->name('index');
        Route::post('/', 'store')->middleware('throttle:20,1')->name('store');
        Route::get('{order}', 'show')->whereNumber('order')->name('show');
    });

    // Invoices: the customer's orders with their payment (signed in)
    Route::middleware('auth:sanctum')->prefix('invoices')->name('invoices.')->controller(InvoiceController::class)->group(function () {
        Route::get('/', 'index')->name('index');
        Route::get('{order}', 'show')->whereNumber('order')->name('show');
    });

    // Telegram bot updates (checked against TELEGRAM_WEBHOOK_SECRET)
    Route::post('telegram/webhook', TelegramWebhookController::class)->name('telegram.webhook');

    // Catalogue (public)
    Route::prefix('admin')->name('admin.')->middleware(['auth:sanctum', 'can:manage-catalog'])->group(function () {
        Route::get('products', [AdminCatalogController::class, 'products'])->name('products.index');
        Route::patch('products/{product}', [AdminCatalogController::class, 'updateProduct'])->whereNumber('product')->name('products.update');
        Route::post('categories', [AdminCatalogController::class, 'storeCategory'])->name('categories.store');
        Route::patch('categories/{category}', [AdminCatalogController::class, 'updateCategory'])->name('categories.update');
    });

    Route::get('categories', [CategoryController::class, 'index'])->name('categories.index');
    Route::apiResource('products', ProductController::class)->only(['index', 'show']);
    Route::get('products/{product}/reviews', [ProductReviewController::class, 'index'])->whereNumber('product')->name('products.reviews.index');
    Route::post('products/{product}/reviews', [ProductReviewController::class, 'store'])->whereNumber('product')->middleware(['auth:sanctum', 'throttle:20,1'])->name('products.reviews.store');
    Route::apiResource('farmers', FarmerController::class)->only(['index', 'show']);
});
