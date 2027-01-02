<?php

namespace App\Console\Commands;

use App\Models\PaywayPayment;
use App\Services\BakongService;
use App\Services\PaywayService;
use Illuminate\Console\Command;

class ReconcilePaywayPayments extends Command
{
    protected $signature = 'payway:reconcile';

    protected $description = 'Verify PayWay payments and release expired stock reservations';

    public function handle(PaywayService $payway, BakongService $bakong): int
    {
        if (! config('payway.api_key') && ! $bakong->enabled()) {
            return self::SUCCESS;
        }
        PaywayPayment::whereIn('status', ['pending', 'expired', 'failed'])
            ->where('created_at', '>', now()->subDays(6))
            ->where(function ($q) {
                $q->whereNull('verified_at')->orWhere('verified_at', '<', now()->subMinutes(5));
            })
            ->chunkById(100, function ($payments) use ($payway) {
                foreach ($payments as $payment) {
                    try {
                        $payway->verify($payment);
                    } catch (\Throwable) {
                        $this->warn('Unable to verify payment '.$payment->id.'. Will retry.');
                    }
                }
            });

        return self::SUCCESS;
    }
}
