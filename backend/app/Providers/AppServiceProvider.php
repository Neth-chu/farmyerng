<?php

namespace App\Providers;

use App\Models\User;
use App\Services\Sms\LogSmsSender;
use App\Services\Sms\SmsSender;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        // No SMS provider yet: codes are written to the log. Bind a real
        // sender here once one is chosen.
        $this->app->bind(SmsSender::class, LogSmsSender::class);
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        Gate::define('manage-catalog', fn (User $user) => $user->is_admin);

        // Per IP and per endpoint, plus per email address or phone where one is sent,
        // so guessing codes or passwords for one account is slow from anywhere.
        $limit = fn (int $perMinute) => function (Request $request) use ($perMinute) {
            $route = $request->route()?->getName() ?? $request->path();
            $limits = [Limit::perMinute($perMinute)->by($route.'|'.$request->ip())];

            if (is_string($email = $request->input('email'))) {
                $limits[] = Limit::perMinute($perMinute)->by($route.'|'.strtolower(trim($email)));
            }

            if (is_string($phone = $request->input('phone'))) {
                $limits[] = Limit::perMinute($perMinute)->by($route.'|'.preg_replace('/\D/', '', $phone));
            }

            return $limits;
        };

        RateLimiter::for('auth', $limit(6));
        RateLimiter::for('auth-codes', $limit(10));
        RateLimiter::for('auth-social', $limit(10));
    }
}
