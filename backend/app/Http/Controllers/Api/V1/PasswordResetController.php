<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Auth\ForgotPasswordRequest;
use App\Http\Requests\Api\V1\Auth\ResetPasswordRequest;
use App\Http\Requests\Api\V1\Auth\VerifyResetOtpRequest;
use App\Models\EmailOtp;
use App\Services\AuthService;
use Illuminate\Http\JsonResponse;

/** Forgot password: email a code, check it, then set a new password. */
class PasswordResetController extends Controller
{
    public function __construct(private readonly AuthService $auth) {}

    public function forgot(ForgotPasswordRequest $request): JsonResponse
    {
        $resendIn = $this->auth->sendCode($request->validated('email'), EmailOtp::RESET_PASSWORD);

        return response()->json([
            'message' => 'If an account uses this email, we have sent it a reset code.',
            'resend_in' => $resendIn,
            'expires_in' => config('auth.otp.ttl') * 60,
        ]);
    }

    public function verify(VerifyResetOtpRequest $request): JsonResponse
    {
        $result = $this->auth->verifyResetCode($request->validated('email'), $request->validated('otp'));

        return response()->json(['message' => 'Code verified. Choose a new password.'] + $result);
    }

    public function reset(ResetPasswordRequest $request): JsonResponse
    {
        $this->auth->resetPassword(
            $request->validated('email'),
            $request->validated('reset_token'),
            $request->validated('password'),
        );

        return response()->json(['message' => 'Your password has been changed. Please sign in.']);
    }
}
