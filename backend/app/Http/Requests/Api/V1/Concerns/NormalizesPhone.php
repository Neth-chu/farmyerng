<?php

namespace App\Http\Requests\Api\V1\Concerns;

/** Strips spaces, dashes and brackets from "phone": "+855 12-345 678" → "+85512345678". */
trait NormalizesPhone
{
    protected function prepareForValidation(): void
    {
        if (is_string($this->input('phone'))) {
            $this->merge(['phone' => preg_replace('/[\s\-().]/', '', $this->input('phone'))]);
        }
    }
}
