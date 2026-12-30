<?php

namespace App\Http\Resources\V1;

use App\Models\Order;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Order */
class OrderResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'number' => $this->number,
            'status' => $this->status,
            'payment' => [
                'method' => $this->payment_method,
                'status' => $this->payment_status,
            ],
            'address' => [
                'label' => $this->address_label,
                'line' => $this->address_line,
                'phone' => $this->phone,
            ],
            'delivery' => [
                'date' => $this->delivery_on->toDateString(),
                'window' => $this->delivery_window,
            ],
            'items' => $this->whenLoaded('items', fn () => $this->items->map(fn ($item) => [
                'product_id' => $item->product_id,
                'name' => $item->name,
                'emoji' => $item->emoji,
                // From the listing, while it still exists.
                'tint' => $item->relationLoaded('product') ? $item->product?->tint : null,
                'farm' => $item->relationLoaded('farmer') ? $item->farmer?->name : null,
                'unit' => $item->unit,
                'unit_price' => (float) $item->unit_price,
                'quantity' => (float) $item->quantity,
                'line_total' => (float) $item->line_total,
            ])),
            'subtotal' => (float) $this->subtotal,
            'delivery_fee' => (float) $this->delivery_fee,
            'total' => (float) $this->total,
            'placed_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
