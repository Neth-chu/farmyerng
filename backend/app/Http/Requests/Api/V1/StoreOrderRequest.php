<?php

namespace App\Http\Requests\Api\V1;

use App\Models\Order;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

/** Checkout: what is in the cart, where and when to deliver, and how to pay. */
class StoreOrderRequest extends FormRequest
{
    public const MAX_ITEMS = 50;

    public const MAX_QUANTITY = 99;

    public function rules(): array
    {
        return [
            'payment_method' => ['required', Rule::in(Order::PAYMENT_METHODS)],
            'delivery_slot' => ['required', Rule::in(array_keys(Order::WINDOWS))],
            'address' => ['required', 'array'],
            'address.label' => ['required', 'string', 'max:40'],
            'address.line' => ['required', 'string', 'max:160'],
            'address.phone' => ['required', 'string', 'max:20', 'regex:/^\+?[0-9 ()-]{6,20}$/'],
            'items' => ['required', 'array', 'min:1', 'max:'.self::MAX_ITEMS],
            'items.*.product_id' => ['required', 'integer', 'distinct'],
            'items.*.quantity' => ['required', 'integer', 'min:1', 'max:'.self::MAX_QUANTITY],
        ];
    }

    public function after(): array
    {
        return [
            function (Validator $validator) {
                $method = $this->input('payment_method');
                if (in_array($method, Order::PAYMENT_METHODS, true) && ! in_array($method, Order::PAYABLE_METHODS, true)) {
                    $validator->errors()->add('payment_method', 'This way to pay is not available yet. Choose cash on delivery.');
                }
            },
        ];
    }

    public function messages(): array
    {
        return [
            'items.required' => 'Your cart is empty.',
            'items.min' => 'Your cart is empty.',
            'address.label.required' => 'Add a delivery address.',
            'address.line.required' => 'Add a delivery address.',
            'address.phone.required' => 'Add a phone number for the driver.',
            'address.phone.regex' => 'Enter a valid phone number.',
        ];
    }
}
