<?php

namespace App\Http\Requests\Api\V1\Concerns;

/** Trims and lowercases "email" so Dara@Gmail.com and dara@gmail.com match. */
trait NormalizesEmail
{
    protected function prepareForValidation(): void
    {
        if (is_string($this->input('email'))) {
            $this->merge(['email' => strtolower(trim($this->input('email')))]);
        }
    }
}
