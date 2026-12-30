<?php

namespace App\Http\Requests\Api\V1;

use App\Models\Product;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/** Quick changes from "My products": publish, pause, price and stock. */
class UpdateFarmerProductRequest extends FormRequest
{
    public function rules(): array
    {
        return [
            'status' => ['sometimes', Rule::in([Product::PUBLISHED, Product::PAUSED, Product::DRAFT])],
            'price' => ['sometimes', 'numeric', 'min:0.01', 'max:99999'],
            'stock_quantity' => ['sometimes', 'numeric', 'min:0', 'max:9999999'],
            'availability' => ['sometimes', Rule::in(Product::AVAILABILITY)],
        ];
    }

    public function messages(): array
    {
        return [
            'price.min' => 'Enter a price above $0.',
            'stock_quantity.min' => 'Stock cannot be below 0.',
        ];
    }
}
