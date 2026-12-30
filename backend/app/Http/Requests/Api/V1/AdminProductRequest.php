<?php

namespace App\Http\Requests\Api\V1;

use App\Models\Product;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class AdminProductRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->can('manage-catalog') ?? false;
    }

    public function rules(): array
    {
        return [
            'name' => ['sometimes', 'required', 'string', 'max:120'],
            'price' => ['sometimes', 'required', 'numeric', 'min:0.01', 'max:99999'],
            'category' => ['sometimes', 'required', 'string', 'exists:categories,slug'],
            'availability' => ['sometimes', 'required', Rule::in(Product::AVAILABILITY)],
        ];
    }
}
