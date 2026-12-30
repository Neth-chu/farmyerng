<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['product_id', 'path', 'position'])]
class ProductPhoto extends Model
{
    public const DISK = 'public';

    /** @return BelongsTo<Product, $this> */
    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }

    /** Full URL on the host the app called, so emulators get a reachable address. */
    public function url(): string
    {
        return asset('storage/'.$this->path);
    }
}
