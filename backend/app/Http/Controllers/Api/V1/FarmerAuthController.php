<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Auth\FarmerLoginRequest;
use App\Http\Requests\Api\V1\Auth\FarmerRegisterRequest;
use App\Http\Requests\Api\V1\Auth\FarmerResendOtpRequest;
use App\Http\Requests\Api\V1\Auth\FarmerVerifyOtpRequest;
use App\Http\Resources\V1\UserResource;
use App\Services\AuthService;
use App\Services\Telegram\TelegramPhoneCodeService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;

/** Farmer accounts: phone number and password, verified by SMS code. */
class FarmerAuthController extends Controller
{
    public function __construct(private readonly AuthService $auth) {}

    /**
     * Creates the account and texts a code; the token comes from verify-otp.
     * While codes are off (auth.otp.required) the token is in this answer.
     */
    public function register(FarmerRegisterRequest $request): JsonResponse
    {
        $user = $this->auth->registerFarmer($request->safe()->only(['name', 'phone', 'password']));

        if (! $this->auth->codesRequired()) {
            return response()->json([
                'message' => 'Your account is ready.',
                'verification_required' => false,
                'user' => new UserResource($user->load('farmer')),
                'token' => $this->auth->issueToken($user, $request->validated('device_name')),
                'is_new_user' => true,
            ], Response::HTTP_CREATED);
        }

        return response()->json([
            'message' => 'We sent a 6-digit code to your phone.',
            'phone' => $user->phone,
            'verification_required' => true,
            'resend_in' => config('auth.otp.resend_after'),
            'expires_in' => config('auth.otp.ttl') * 60,
        ], Response::HTTP_CREATED);
    }

    public function verify(FarmerVerifyOtpRequest $request): JsonResponse
    {
        $result = $this->auth->verifyFarmerPhone(
            $request->validated('phone'),
            $request->validated('otp'),
            $request->validated('device_name'),
        );

        return response()->json([
            'message' => 'Your phone number is verified.',
            'user' => new UserResource($result['user']),
            'token' => $result['token'],
            'is_new_user' => true,
        ]);
    }

    public function resend(FarmerResendOtpRequest $request): JsonResponse
    {
        $resendIn = $this->auth->sendFarmerCode($request->validated('phone'));

        return response()->json([
            'message' => 'If this number needs a code, we have sent one.',
            'resend_in' => $resendIn,
            'expires_in' => config('auth.otp.ttl') * 60,
        ]);
    }

    /**
     * A one-time Telegram link: the bot asks the farmer to share their
     * number and, if it matches, sends the code there instead of by SMS.
     */
    public function telegramCode(FarmerResendOtpRequest $request, TelegramPhoneCodeService $telegram): JsonResponse
    {
        abort_unless($telegram->isAvailable(), Response::HTTP_SERVICE_UNAVAILABLE, 'Telegram codes are not available right now. Use the SMS code.');

        return response()->json([
            'bot_url' => $telegram->link($request->validated('phone')),
            'expires_in' => 600,
        ]);
    }

    public function login(FarmerLoginRequest $request): JsonResponse
    {
        $result = $this->auth->loginFarmer(
            $request->validated('phone'),
            $request->validated('password'),
            $request->validated('device_name'),
        );

        return response()->json([
            'user' => new UserResource($result['user']),
            'token' => $result['token'],
        ]);
    }
}
