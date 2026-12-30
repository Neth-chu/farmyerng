<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Auth\GoogleLoginRequest;
use App\Http\Resources\V1\UserResource;
use App\Services\AuthService;
use Illuminate\Http\JsonResponse;

/** Sign in or sign up with a Google ID token from the app. */
class GoogleAuthController extends Controller
{
    public function __construct(private readonly AuthService $auth) {}

    public function __invoke(GoogleLoginRequest $request): JsonResponse
    {
        $result = $this->auth->loginWithGoogle(
            $request->validated('id_token'),
            $request->validated('device_name'),
        );

        return response()->json([
            'user' => new UserResource($result['user']),
            'token' => $result['token'],
            'is_new_user' => $result['is_new_user'],
        ]);
    }
}
