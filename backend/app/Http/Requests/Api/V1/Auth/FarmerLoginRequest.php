<?php

namespace App\Http\Requests\Api\V1\Auth;

use App\Http\Requests\Api\V1\Concerns\NormalizesPhone;
use Illuminate\Foundation\Http\FormRequest;

class FarmerLoginRequest extends FormRequest
{
    use NormalizesPhone;

    public function rules(): array
    {
        return [
            // International format: + then country code and number, no leading 0.
            'phone' => ['required', 'string', 'regex:/^\+[1-9]\d{7,14}$/'],
            'password' => ['required', 'string', 'max:255'],
            'device_name' => ['nullable', 'string', 'max:255'],
        ];
    }

    public function messages(): array
    {
        return [
            'phone.regex' => 'Enter a valid phone number.',
        ];
    }
}
