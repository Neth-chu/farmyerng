<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Auth\SendOtpRequest;
use App\Http\Requests\Api\V1\Auth\VerifyOtpRequest;
use App\Http\Resources\V1\UserResource;
use App\Services\AuthService;
use Illuminate\Http\JsonResponse;

/** Email codes: send / resend, and verify a new account. */
class EmailVerificationController extends Controller
{
    public function __construct(private readonly AuthService $auth) {}

    public function send(SendOtpRequest $request): JsonResponse
    {
        $resendIn = $this->auth->sendCode($request->validated('email'), $request->purpose());

        return response()->json([
            'message' => 'If this email needs a code, we have sent one.',
            'resend_in' => $resendIn,
            'expires_in' => config('auth.otp.ttl') * 60,
        ]);
    }

    public function verify(VerifyOtpRequest $request): JsonResponse
    {
        $result = $this->auth->verifyEmail(
            $request->validated('email'),
            $request->validated('otp'),
            $request->validated('device_name'),
        );

        return response()->json([
            'message' => 'Your email is verified.',
            'user' => new UserResource($result['user']),
            'token' => $result['token'],
        ]);
    }
}
