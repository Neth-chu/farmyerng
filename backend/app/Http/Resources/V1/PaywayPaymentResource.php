<?php

namespace App\Http\Resources\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Facades\URL;

class PaywayPaymentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $data = $this->gateway_data ?? [];

        return [
            'id' => $this->id,
            'status' => $this->status,
            'method' => $this->order->payment_method,
            'amount' => (float) $this->order->total,
            'currency' => $this->currency,
            'expires_at' => $this->expires_at->toIso8601String(),
            'qr_image' => $data['qrImage'] ?? null,
            'aba_deeplink' => $data['abapay_deeplink'] ?? null,
            'checkout_url' => $this->status === 'pending' && $this->expires_at->isFuture()
                ? URL::temporarySignedRoute('api.v1.payway.checkout', $this->expires_at, ['payment' => $this->id], absolute: false) : null,
            'order' => $this->status === 'paid' ? new OrderResource($this->order) : null,
        ];
    }
}
