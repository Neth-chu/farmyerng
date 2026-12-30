<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** A six-digit code sent by SMS to verify a farmer's phone number. */
#[Fillable(['user_id', 'phone', 'otp_hash', 'purpose', 'expires_at', 'attempts', 'verified_at', 'used_at'])]
#[Hidden(['otp_hash'])]
class PhoneOtp extends Model
{
    public const VERIFY_PHONE = 'verify_phone';

    public const UPDATED_AT = null;

    protected function casts(): array
    {
        return [
            'attempts' => 'integer',
            'expires_at' => 'datetime',
            'verified_at' => 'datetime',
            'used_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** Codes for one number and purpose, newest first. */
    public function scopeFor(Builder $query, string $phone, string $purpose): void
    {
        $query->where('phone', $phone)->where('purpose', $purpose)->latest('id');
    }

    public function isExpired(): bool
    {
        return $this->expires_at->isPast();
    }
}
