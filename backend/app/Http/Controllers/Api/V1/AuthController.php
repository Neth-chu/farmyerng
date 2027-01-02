<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Auth\LoginRequest;
use App\Http\Requests\Api\V1\Auth\RegisterRequest;
use App\Http\Resources\V1\UserResource;
use App\Models\User;
use App\Services\AuthService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class AuthController extends Controller
{
    public function __construct(private readonly AuthService $auth) {}

    /**
     * Creates the account and emails a code; the token comes from verify-otp.
     * While codes are off (auth.otp.required) the token is in this answer.
     */
    public function register(RegisterRequest $request): JsonResponse
    {
        $user = $this->auth->register($request->safe()->only(['name', 'email', 'password']));

        if (! $this->auth->codesRequired()) {
            return response()->json([
                'message' => 'Your account is ready.',
                'verification_required' => false,
                'user' => new UserResource($user),
                'token' => $this->auth->issueToken($user, $request->validated('device_name')),
                'is_new_user' => true,
            ], Response::HTTP_CREATED);
        }

        return response()->json([
            'message' => 'We sent a 6-digit code to your email.',
            'email' => $user->email,
            'verification_required' => true,
            'resend_in' => config('auth.otp.resend_after'),
            'expires_in' => config('auth.otp.ttl') * 60,
        ], Response::HTTP_CREATED);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $result = $this->auth->login(
            $request->validated('email'),
            $request->validated('password'),
            $request->validated('device_name'),
        );

        return $this->tokenResponse($result);
    }

    public function me(Request $request): UserResource
    {
        return new UserResource($request->user());
    }

    public function logout(Request $request): Response
    {
        $this->auth->logout($request->user());

        return response()->noContent();
    }

    /** @param  array{user: User, token: string}  $result */
    private function tokenResponse(array $result, int $status = Response::HTTP_OK): JsonResponse
    {
        return response()->json([
            'user' => new UserResource($result['user']),
            'token' => $result['token'],
        ], $status);
    }
}
