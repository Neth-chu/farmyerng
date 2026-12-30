<?php

namespace App\Http\Resources\V1;

use Illuminate\Http\Request;

class AdminProductResource extends ProductResource
{
    public function toArray(Request $request): array
    {
        return [...parent::toArray($request), 'status' => $this->status, 'availability' => $this->availability];
    }
}
