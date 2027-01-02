<?php

namespace App\Http\Resources\V1;

use App\Models\Order;
use Illuminate\Http\Request;

/**
 * An order seen as a payment: OrderResource plus its invoice.
 *
 * @mixin Order
 */
class InvoiceResource extends OrderResource
{
    public function toArray(Request $request): array
    {
        $order = parent::toArray($request);
        $payment = $this->payment;
        $status = $this->resource->invoiceStatus();

        // Same order as OrderResource's items.
        $order['items'] = $this->items->values()
            ->map(fn ($item, int $i) => $order['items'][$i] + ['category' => $item->product?->category?->name])
            ->all();

        return $order + [
            'invoice' => [
                // Only money that was received gets an invoice.
                'number' => $this->resource->invoiceNumber(),
                'status' => $status,
                'paid_at' => in_array($status, ['paid', 'refunded'], true) ? $payment?->verified_at?->toIso8601String() : null,
                'payment_id' => $payment?->id,
                'transaction_id' => $payment?->transaction_id,
                'provider' => match (true) {
                    $payment === null => null,
                    $payment->isTest() => 'test',
                    $payment->isBakong() => 'bakong',
                    default => 'payway',
                },
            ],
            'customer' => [
                'name' => $this->user->name,
                'email' => $this->user->email,
            ],
        ];
    }
}
