<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** A pending or completed "Continue with Telegram" attempt. */
#[Fillable(['code', 'poll_token_hash', 'device_name', 'user_id', 'is_new_user', 'completed_at', 'expires_at'])]
#[Hidden(['poll_token_hash'])]
class TelegramLogin extends Model
{
    protected function casts(): array
    {
        return [
            'is_new_user' => 'boolean',
            'completed_at' => 'datetime',
            'expires_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** Not yet confirmed in Telegram and not expired. */
    public function scopePending(Builder $query): void
    {
        $query->whereNull('completed_at')->where('expires_at', '>', now());
    }

    public function isExpired(): bool
    {
        return $this->expires_at->isPast();
    }

    public function isCompleted(): bool
    {
        return $this->completed_at !== null;
    }

    public function matchesPollToken(string $pollToken): bool
    {
        return hash_equals($this->poll_token_hash, hash('sha256', $pollToken));
    }
}
