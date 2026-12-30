<?php

namespace App\Exceptions;

use Exception;
use Illuminate\Http\JsonResponse;

/**
 * An expected sign-in problem the app shows to the person, e.g. a wrong
 * code. Renders as {"message": ..., "error": "<machine code>", ...extra}.
 */
class AuthFlowException extends Exception
{
    /** @param  array<string, mixed>  $extra */
    public function __construct(
        string $message,
        public readonly string $error,
        public readonly int $status = 422,
        public readonly array $extra = [],
    ) {
        parent::__construct($message);
    }

    public function render(): JsonResponse
    {
        return response()->json(
            ['message' => $this->getMessage(), 'error' => $this->error] + $this->extra,
            $this->status,
        );
    }
}
