<?php

namespace Tests\Feature\Api\V1;

use App\Models\TelegramLogin;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Factory as HttpFactory;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class TelegramAuthTest extends TestCase
{
    use RefreshDatabase;

    private const SECRET = 'test-webhook-secret';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.telegram.bot_token' => '123:abc',
            'services.telegram.bot_username' => 'FarmYerngBot',
            'services.telegram.webhook_secret' => self::SECRET,
            'services.telegram.app_return_url' => null,
        ]);
        Http::fake(['api.telegram.org/*' => Http::response(['ok' => true, 'result' => []])]);
    }

    /** @return array{code: string, poll_token: string} */
    private function startLogin(): array
    {
        return $this->postJson('/api/v1/auth/telegram', ['device_name' => 'Pixel'])
            ->assertCreated()
            ->json('data');
    }

    private function sendStart(string $text, int $telegramId = 777, array $from = []): void
    {
        $this->withHeader('X-Telegram-Bot-Api-Secret-Token', self::SECRET)
            ->postJson('/api/v1/telegram/webhook', [
                'update_id' => 1,
                'message' => [
                    'message_id' => 5,
                    'text' => $text,
                    'chat' => ['id' => $telegramId, 'type' => 'private'],
                    'from' => ['id' => $telegramId, 'is_bot' => false, 'first_name' => 'Sokha', 'last_name' => 'Chan', 'username' => 'sokha'] + $from,
                ],
            ])
            ->assertOk();
    }

    private function poll(array $login)
    {
        return $this->postJson('/api/v1/auth/telegram/poll', [
            'code' => $login['code'],
            'poll_token' => $login['poll_token'],
        ]);
    }

    public function test_start_returns_a_bot_link(): void
    {
        $login = $this->startLogin();

        $this->assertSame('https://t.me/FarmYerngBot?start='.$login['code'], $login['bot_url']);
        $this->assertNotEmpty($login['poll_token']);
        $this->poll($login)->assertStatus(202)->assertJsonPath('status', 'pending');
    }

    public function test_start_fails_when_the_bot_is_not_configured(): void
    {
        config(['services.telegram.bot_token' => null]);

        $this->postJson('/api/v1/auth/telegram')->assertStatus(503);
    }

    public function test_new_telegram_user_is_signed_up_and_gets_a_token_once(): void
    {
        $login = $this->startLogin();
        $this->sendStart('/start '.$login['code']);

        $token = $this->poll($login)
            ->assertOk()
            ->assertJsonPath('is_new_user', true)
            ->assertJsonPath('user.name', 'Sokha Chan')
            ->assertJsonPath('user.telegram_username', 'sokha')
            ->json('token');

        $this->withToken($token)->getJson('/api/v1/auth/me')->assertOk()->assertJsonPath('data.name', 'Sokha Chan');
        $this->assertDatabaseHas('users', ['telegram_id' => 777, 'email' => null]);

        // The token is handed out only once.
        $this->poll($login)->assertNotFound();

        Http::assertSent(fn ($request) => str_contains($request->url(), 'sendMessage')
            && $request['chat_id'] === 777
            && str_contains($request['text'], 'signed in')
            && $request['reply_markup']['inline_keyboard'][0][0] === [
                'text' => 'Open FarmYerng',
                'url' => route('telegram.return'),
            ]);
    }

    public function test_sign_in_reply_falls_back_to_plain_text_when_the_button_is_refused(): void
    {
        // Replace setUp's fake: the first matching stub wins.
        Http::swap(new HttpFactory);
        Http::fake(['api.telegram.org/*' => function ($request) {
            return isset($request['reply_markup'])
                ? Http::response(['ok' => false, 'description' => 'Bad Request: BUTTON_URL_INVALID'], 400)
                : Http::response(['ok' => true, 'result' => []]);
        }]);

        $login = $this->startLogin();
        $this->sendStart('/start '.$login['code']);

        $this->poll($login)->assertOk();
        Http::assertSent(fn ($request) => ! isset($request['reply_markup'])
            && str_contains($request['text'] ?? '', 'signed in'));
    }

    public function test_return_page_hands_off_to_the_app(): void
    {
        $this->get('/telegram/return')
            ->assertOk()
            ->assertSee('farmyerng://telegram-signed-in', false)
            ->assertSee('Open FarmYerng');
    }

    public function test_existing_telegram_user_signs_in_to_the_same_account(): void
    {
        $user = User::factory()->create(['telegram_id' => 777, 'name' => 'Old name']);

        $login = $this->startLogin();
        $this->sendStart('/start '.$login['code']);

        $this->poll($login)
            ->assertOk()
            ->assertJsonPath('is_new_user', false)
            ->assertJsonPath('user.id', $user->id)
            ->assertJsonPath('user.name', 'Old name');
        $this->assertSame(1, User::count());
    }

    public function test_wrong_poll_token_is_rejected(): void
    {
        $login = $this->startLogin();
        $this->sendStart('/start '.$login['code']);

        $this->poll(['code' => $login['code'], 'poll_token' => 'guess'])->assertNotFound();
        $this->assertNull(User::first()?->tokens()->first());
    }

    public function test_expired_link_is_not_accepted(): void
    {
        $login = $this->startLogin();
        TelegramLogin::query()->update(['expires_at' => now()->subMinute()]);

        $this->sendStart('/start '.$login['code']);

        $this->poll($login)->assertStatus(410);
        $this->assertSame(0, User::count());
        Http::assertSent(fn ($request) => str_contains($request['text'] ?? '', 'expired'));
    }

    public function test_webhook_requires_the_secret(): void
    {
        $this->withHeader('X-Telegram-Bot-Api-Secret-Token', 'wrong')
            ->postJson('/api/v1/telegram/webhook', ['update_id' => 1])
            ->assertForbidden();

        $this->postJson('/api/v1/telegram/webhook', ['update_id' => 1])->assertForbidden();
    }

    public function test_plain_start_gets_a_welcome_message(): void
    {
        $this->sendStart('/start');

        $this->assertSame(0, User::count());
        Http::assertSent(fn ($request) => str_contains($request['text'] ?? '', 'Welcome'));
    }
}
