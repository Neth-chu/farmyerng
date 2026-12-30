<?php

namespace App\Http\Resources\V1;

use App\Models\Farmer;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Farmer */
class FarmerResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'province' => $this->province,
            'specialty' => $this->specialty,
            'emoji' => $this->emoji,
            'rating' => $this->rating,
            'products' => ProductResource::collection($this->whenLoaded('products')),
        ];
    }
}
