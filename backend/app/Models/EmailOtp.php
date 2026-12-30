<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** A six-digit code emailed to verify an account or reset a password. */
#[Fillable(['user_id', 'email', 'otp_hash', 'purpose', 'expires_at', 'attempts', 'verified_at', 'reset_token_hash', 'used_at'])]
#[Hidden(['otp_hash', 'reset_token_hash'])]
class EmailOtp extends Model
{
    public const VERIFY_EMAIL = 'verify_email';

    public const RESET_PASSWORD = 'reset_password';

    public const PURPOSES = [self::VERIFY_EMAIL, self::RESET_PASSWORD];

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

    /** Codes for one address and purpose, newest first. */
    public function scopeFor(Builder $query, string $email, string $purpose): void
    {
        $query->where('email', $email)->where('purpose', $purpose)->latest('id');
    }

    public function isExpired(): bool
    {
        return $this->expires_at->isPast();
    }
}
