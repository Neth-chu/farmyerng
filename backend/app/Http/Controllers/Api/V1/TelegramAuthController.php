<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Auth\TelegramPollRequest;
use App\Http\Requests\Api\V1\Auth\TelegramStartRequest;
use App\Http\Resources\V1\TelegramLoginResource;
use App\Http\Resources\V1\UserResource;
use App\Services\Telegram\TelegramAuthService;
use App\Services\Telegram\TelegramBot;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;

/** Sign in or sign up with Telegram (see TelegramAuthService). */
class TelegramAuthController extends Controller
{
    public function __construct(
        private readonly TelegramAuthService $telegram,
        private readonly TelegramBot $bot,
    ) {}

    public function start(TelegramStartRequest $request): JsonResponse
    {
        if (! $this->bot->isConfigured()) {
            return response()->json([
                'message' => 'Telegram sign-in is not available right now.',
            ], Response::HTTP_SERVICE_UNAVAILABLE);
        }

        $result = $this->telegram->start($request->validated('device_name'));

        return (new TelegramLoginResource($result['login'], $result['poll_token'], $result['bot_url']))
            ->response()
            ->setStatusCode(Response::HTTP_CREATED);
    }

    public function poll(TelegramPollRequest $request): JsonResponse
    {
        $result = $this->telegram->poll(
            $request->validated('code'),
            $request->validated('poll_token'),
        );

        return match ($result['status']) {
            'pending' => response()->json(['status' => 'pending'], Response::HTTP_ACCEPTED),
            'expired' => response()->json([
                'status' => 'expired',
                'message' => 'This sign-in request expired. Please try again.',
            ], Response::HTTP_GONE),
            'invalid' => response()->json([
                'status' => 'invalid',
                'message' => 'Sign-in request not found.',
            ], Response::HTTP_NOT_FOUND),
            'completed' => response()->json([
                'status' => 'completed',
                'user' => new UserResource($result['user']),
                'token' => $result['token'],
                'is_new_user' => $result['is_new_user'],
            ]),
        };
    }
}
