<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class AdminDashboardRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'q' => ['nullable', 'string', 'max:100'],
            'period' => ['nullable', Rule::in(['week', 'month'])],
            'status' => ['nullable', Rule::in(['placed', 'confirmed', 'preparing', 'out_for_delivery', 'delivered', 'cancelled'])],
            'page' => ['nullable', 'integer', 'min:1'],
        ];
    }
}
