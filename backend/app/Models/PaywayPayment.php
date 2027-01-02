<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class PaywayPayment extends Model
{
    protected $guarded = ['id'];

    protected $hidden = ['gateway_data', 'idempotency_key', 'fingerprint'];

    protected function casts(): array
    {
        return ['gateway_data' => 'encrypted:array', 'expires_at' => 'datetime', 'verified_at' => 'datetime', 'stock_released' => 'boolean'];
    }

    /** A sample payment from local test mode, unknown to PayWay. */
    public function isTest(): bool
    {
        return ($this->gateway_data['test'] ?? false) === true;
    }

    /** Paid straight to Bakong; PayWay knows nothing about it. */
    public function isBakong(): bool
    {
        return ($this->gateway_data['provider'] ?? null) === 'bakong';
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
