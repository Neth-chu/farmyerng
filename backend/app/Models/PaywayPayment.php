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

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
