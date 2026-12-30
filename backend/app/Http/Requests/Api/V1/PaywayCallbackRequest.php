<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class PaywayCallbackRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $this->merge(['tran_id' => $this->input('tran_id', $this->input('tranId'))]);
    }

    public function rules(): array
    {
        return ['tran_id' => ['required', 'string', 'max:20', 'regex:/^[a-zA-Z0-9]+$/']];
    }
}
