<?php

namespace App\Http\Resources\V1;

use App\Models\Product;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Product */
class ProductResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'emoji' => $this->emoji,
            'tint' => $this->tint,
            'price' => $this->price === null ? null : (float) $this->price,
            'unit' => $this->unit,
            'category' => $this->whenLoaded('category', fn () => $this->category?->slug),
            'farm' => $this->whenLoaded('farmer', fn () => $this->farmer->name),
            'farmer_id' => $this->farmer_id,
            'is_available' => $this->is_available,
            // What the farm charges to deliver this product; null when it is
            // pickup only or no fee is set.
            'delivery_fee' => $this->delivery && $this->delivery_fee !== null ? (float) $this->delivery_fee : null,
            'photo' => $this->whenLoaded('photos', fn () => $this->photos->first()?->url()),
        ];
    }
}
