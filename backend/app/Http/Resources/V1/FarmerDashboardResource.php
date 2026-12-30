<?php

namespace App\Http\Resources\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Shapes FarmerDashboardService::summary(). */
class FarmerDashboardResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $farmer = $this->resource['farmer'];

        return [
            'farm' => [
                'id' => $farmer->id,
                'name' => $farmer->name,
                'province' => $farmer->province,
                'emoji' => $farmer->emoji,
            ],
            'products' => $this->resource['products'],
            'orders' => $this->resource['orders'],
            'sales' => $this->resource['sales'],
            'stock' => $this->resource['stock'],
        ];
    }
}
