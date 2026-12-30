<?php

use App\Http\Controllers\AdminWebController;
use Illuminate\Support\Facades\Route;

Route::get('/', [AdminWebController::class, 'show'])->name('admin.home');
Route::post('/admin/login', [AdminWebController::class, 'login'])->middleware('throttle:auth')->name('admin.login');
Route::post('/admin/logout', [AdminWebController::class, 'logout'])->name('admin.logout');
Route::middleware(['auth', 'can:manage-catalog'])->group(function () {
    Route::get('/admin/{section}', [AdminWebController::class, 'show'])
        ->whereIn('section', ['orders', 'products', 'categories', 'farmers'])->name('admin.section');
    Route::patch('/admin/products/{product}', [AdminWebController::class, 'updateProduct'])->name('admin.product.update');
    Route::post('/admin/categories', [AdminWebController::class, 'storeCategory'])->name('admin.category.store');
    Route::patch('/admin/categories/{category}', [AdminWebController::class, 'updateCategory'])->name('admin.category.update');
});

// Behind the bot's "Open FarmYerng" button: Telegram buttons only take web
// links, so this page hands off to the app's own farmyerng:// link.
Route::view('/telegram/return', 'telegram-return', [
    'appLink' => 'farmyerng://telegram-signed-in',
])->name('telegram.return');
