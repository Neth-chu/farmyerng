<?php

namespace App\Http\Requests\Api\V1\Auth;

use App\Http\Requests\Api\V1\Concerns\NormalizesPhone;
use Illuminate\Foundation\Http\FormRequest;

class FarmerVerifyOtpRequest extends FormRequest
{
    use NormalizesPhone;

    public function rules(): array
    {
        return [
            'phone' => ['required', 'string', 'regex:/^\+[1-9]\d{7,14}$/'],
            'otp' => ['required', 'string', 'digits:6'],
            'device_name' => ['nullable', 'string', 'max:255'],
        ];
    }
}
