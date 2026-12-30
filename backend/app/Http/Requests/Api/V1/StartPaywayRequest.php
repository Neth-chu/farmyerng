<?php

namespace App\Http\Requests\Api\V1;

use App\Services\PaywayService;
use Illuminate\Validation\Rule;

class StartPaywayRequest extends StoreOrderRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    public function rules(): array
    {
        return array_replace(parent::rules(), [
            'payment_method' => ['required', Rule::in(PaywayService::METHODS)],
            'idempotency_key' => ['required', 'string', 'regex:/^[a-zA-Z0-9_-]{16,64}$/'],
        ]);
    }

    public function after(): array
    {
        return [];
    }
}
