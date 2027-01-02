<?php

namespace App\Http\Resources\V1;

use App\Models\Product;
use Illuminate\Http\Request;

/**
 * One product for the customer "Product detail" screen: the card fields
 * plus everything the farmer shared on the listing. The farm's contact
 * phone stays private.
 *
 * @mixin Product
 */
class ProductDetailResource extends ProductResource
{
    public function toArray(Request $request): array
    {
        $quantity = fn ($v) => $v === null ? null : (float) $v;

        return parent::toArray($request) + [
            'photos' => $this->whenLoaded('photos', fn () => $this->photos->map->url()->values()),
            'description' => $this->description,
            'variety' => $this->variety,
            'origin' => $this->province === null ? null : implode(', ', array_filter([$this->district, $this->province])),
            'harvested_on' => $this->harvested_on?->toDateString(),
            'stock' => $this->stock_quantity === null ? null : [
                'quantity' => $quantity($this->stock_quantity),
                'unit' => $this->stock_unit ?? $this->unit,
            ],
            'min_order' => $quantity($this->min_order),
            'quality_grade' => $this->quality_grade,
            'production_method' => $this->production_method,
            'is_organic' => $this->is_organic,
            'chemical_free' => $this->chemical_free,
            'delivery' => (bool) $this->delivery,
            'delivery_time' => $this->delivery_time,
            'delivery_areas' => $this->delivery_areas ?? [],
            'farm_pickup' => (bool) $this->farm_pickup,
            'pickup_location' => $this->pickup_location,
            // Average stars, null before the first review, and the latest reviews.
            'rating' => $this->reviews_avg_rating === null ? null : round((float) $this->reviews_avg_rating, 1),
            'review_count' => (int) $this->reviews_count,
            'reviews' => ReviewResource::collection($this->whenLoaded('reviews')),
            'farm_province' => $this->whenLoaded('farmer', fn () => $this->farmer->province),
        ];
    }
}
