<?php

namespace App\Http\Resources\V1;

use App\Models\Product;
use App\Models\ProductPhoto;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * A listing as its farmer sees it, with every field from the upload form.
 *
 * @mixin Product
 */
class FarmerProductResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $money = fn ($v) => $v === null ? null : (float) $v;

        return [
            'id' => $this->id,
            'status' => $this->status,
            'publish_at' => $this->publish_at?->toIso8601String(),
            'name' => $this->name,
            'category' => $this->whenLoaded('category', fn () => $this->category?->slug),
            'emoji' => $this->emoji,
            'description' => $this->description,
            'variety' => $this->variety,
            'location' => [
                'province' => $this->province,
                'district' => $this->district,
                'commune' => $this->commune,
                'village' => $this->village,
            ],
            'photos' => $this->whenLoaded('photos', fn () => $this->photos->map(fn (ProductPhoto $p) => [
                'id' => $p->id,
                'url' => $p->url(),
                'position' => $p->position,
            ])->all()),
            'price' => $money($this->price),
            'unit' => $this->unit,
            'min_order' => $money($this->min_order),
            'wholesale_price' => $money($this->wholesale_price),
            'bulk_discount' => $this->bulk_discount,
            'stock' => [
                'quantity' => $money($this->stock_quantity),
                'unit' => $this->stock_unit,
                'alert_below' => $money($this->low_stock_alert),
                'harvested_on' => $this->harvested_on?->toDateString(),
                'next_harvest_on' => $this->next_harvest_on?->toDateString(),
                'availability' => $this->availability,
            ],
            'quality' => [
                'is_organic' => $this->is_organic,
                'chemical_free' => $this->chemical_free,
                'production_method' => $this->production_method,
                'grade' => $this->quality_grade,
            ],
            'delivery' => [
                'farm_pickup' => $this->farm_pickup,
                'delivery' => $this->delivery,
                'areas' => $this->delivery_areas ?? [],
                'fee' => $money($this->delivery_fee),
                'time' => $this->delivery_time,
                'pickup_location' => $this->pickup_location,
                'contact_phone' => $this->contact_phone,
            ],
            'is_available' => $this->is_available,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
