<?php

namespace App\Models;

use Database\Factories\FarmerFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Scope;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['user_id', 'name', 'province', 'specialty', 'emoji', 'rating'])]
class Farmer extends Model
{
    /** @use HasFactory<FarmerFactory> */
    use HasFactory;

    protected function casts(): array
    {
        return [
            'rating' => 'float',
        ];
    }

    /** Farms with an account; sample farms too when catalog.show_samples is on. */
    #[Scope]
    protected function real(Builder $query): void
    {
        $query->when(! config('catalog.show_samples'), fn (Builder $q) => $q->whereNotNull('user_id'));
    }

    /** Farms with something on sale now. */
    #[Scope]
    protected function selling(Builder $query): void
    {
        $query->whereHas('products', fn (Builder $q) => $q->published()->available());
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** @return HasMany<Product, $this> */
    public function products(): HasMany
    {
        return $this->hasMany(Product::class);
    }
}
