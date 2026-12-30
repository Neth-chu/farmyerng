<?php

namespace App\Http\Resources\V1;

use App\Models\TelegramLogin;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * A new Telegram sign-in attempt. The poll token is shown only here, once.
 *
 * @mixin TelegramLogin
 */
class TelegramLoginResource extends JsonResource
{
    public function __construct(TelegramLogin $login, private readonly string $pollToken, private readonly string $botUrl)
    {
        parent::__construct($login);
    }

    public function toArray(Request $request): array
    {
        return [
            'code' => $this->code,
            'poll_token' => $this->pollToken,
            'bot_url' => $this->botUrl,
            'expires_at' => $this->expires_at,
            'poll_interval' => 2,
        ];
    }
}
