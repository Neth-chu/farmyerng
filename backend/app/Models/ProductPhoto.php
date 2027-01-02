<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\Storage;

#[Fillable(['product_id', 'path', 'position'])]
class ProductPhoto extends Model
{
    /** The disk photos are kept on (PRODUCT_PHOTO_DISK). */
    public static function disk(): string
    {
        return config('filesystems.photos');
    }

    /** @return BelongsTo<Product, $this> */
    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }

    /**
     * Full URL. Photos on this computer use the host the app called, so
     * emulators get a reachable address.
     */
    public function url(): string
    {
        if (self::disk() !== 'public') {
            return Storage::disk(self::disk())->url($this->path);
        }

        return asset('storage/'.$this->path);
    }
}
