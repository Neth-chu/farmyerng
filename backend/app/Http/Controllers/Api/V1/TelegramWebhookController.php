<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\Telegram\TelegramAuthService;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

/** Receives bot updates from Telegram (set up with `php artisan telegram:webhook`). */
class TelegramWebhookController extends Controller
{
    public function __invoke(Request $request, TelegramAuthService $telegram): Response
    {
        $secret = (string) config('services.telegram.webhook_secret');
        $given = (string) $request->header('X-Telegram-Bot-Api-Secret-Token');

        abort_if($secret === '' || ! hash_equals($secret, $given), Response::HTTP_FORBIDDEN);

        $telegram->handleUpdate($request->all());

        return response()->noContent(Response::HTTP_OK);
    }
}
