<?php

namespace App\Http\Requests\Api\V1\Auth;

use App\Http\Requests\Api\V1\Concerns\NormalizesEmail;
use App\Models\EmailOtp;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/** send-otp and resend-otp: purpose defaults to verifying the account. */
class SendOtpRequest extends FormRequest
{
    use NormalizesEmail;

    public function rules(): array
    {
        return [
            'email' => ['required', 'string', 'email', 'max:255'],
            'purpose' => ['sometimes', 'string', Rule::in(EmailOtp::PURPOSES)],
        ];
    }

    public function purpose(): string
    {
        return $this->validated('purpose', EmailOtp::VERIFY_EMAIL);
    }
}
