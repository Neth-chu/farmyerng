<?php

namespace Tests\Feature\Api\V1;

use App\Models\Farmer;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class FarmerTelegramCodeTest extends TestCase
{
    use RefreshDatabase;

    private const SECRET = 'test-webhook-secret';

    private const PHONE = '+85512345678';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.telegram.bot_token' => '123:abc',
            'services.telegram.bot_username' => 'FarmYerngBot',
            'services.telegram.webhook_secret' => self::SECRET,
        ]);
        Http::fake(['api.telegram.org/*' => Http::response(['ok' => true, 'result' => []])]);

        $user = User::factory()->create(['phone' => self::PHONE, 'phone_verified_at' => null]);
        Farmer::factory()->create(['user_id' => $user->id]);
    }

    private function link(string $phone = self::PHONE): string
    {
        return $this->postJson('/api/v1/auth/farmer/telegram-code', ['phone' => $phone])
            ->assertOk()
            ->assertJsonPath('expires_in', 600)
            ->json('bot_url');
    }

    private function message(array $message, int $telegramId = 777): void
    {
        $this->withHeader('X-Telegram-Bot-Api-Secret-Token', self::SECRET)
            ->postJson('/api/v1/telegram/webhook', [
                'update_id' => 1,
                'message' => $message + [
                    'message_id' => 5,
                    'chat' => ['id' => $telegramId, 'type' => 'private'],
                    'from' => ['id' => $telegramId, 'is_bot' => false, 'first_name' => 'Sokha'],
                ],
            ])
            ->assertOk();
    }

    private function start(string $url, int $telegramId = 777): void
    {
        $this->message(['text' => '/start '.substr($url, strpos($url, 'start=') + 6)], $telegramId);
    }

    private function share(string $phone, int $userId = 777, int $telegramId = 777): void
    {
        $this->message(['contact' => ['phone_number' => $phone, 'user_id' => $userId, 'first_name' => 'Sokha']], $telegramId);
    }

    /** Text of the bot's last message. */
    private function lastReply(): string
    {
        $sent = Http::recorded(fn (Request $r) => str_ends_with($r->url(), '/sendMessage'));

        return (string) $sent->last()[0]['text'];
    }

    public function test_sharing_the_signed_up_number_gets_the_code_on_telegram(): void
    {
        $url = $this->link('+855 12 345 678');
        $this->assertStringStartsWith('https://t.me/FarmYerngBot?start=v_', $url);

        $this->start($url);
        Http::assertSent(fn (Request $r) => str_ends_with($r->url(), '/sendMessage')
            && $r['reply_markup']['keyboard'][0][0]['request_contact'] === true);

        // Telegram sends numbers without the plus sign.
        $this->share('85512345678');
        $this->assertMatchesRegularExpression('/^Your FarmYerng code is (\d{6})\./', $this->lastReply());
        preg_match('/(\d{6})/', $this->lastReply(), $m);

        $this->postJson('/api/v1/auth/farmer/verify-otp', ['phone' => self::PHONE, 'otp' => $m[1]])
            ->assertOk()
            ->assertJsonStructure(['token', 'user']);
        $this->assertNotNull(User::where('phone', self::PHONE)->value('phone_verified_at'));
    }

    public function test_a_different_number_gets_no_code(): void
    {
        $this->start($this->link());
        $this->share('+85598765432');

        $this->assertStringContainsString('ending in 432', $this->lastReply());
        $this->assertStringContainsString('ending in 678', $this->lastReply());
        $this->assertDatabaseCount('phone_otps', 0);
    }

    public function test_someone_elses_contact_is_refused(): void
    {
        $this->start($this->link());
        $this->share('+85512345678', userId: 999);

        $this->assertStringContainsString('share your own number', $this->lastReply());
        $this->assertDatabaseCount('phone_otps', 0);
    }

    public function test_a_link_works_once(): void
    {
        $url = $this->link();
        $this->start($url);
        $this->start($url, telegramId: 888);

        $this->assertStringContainsString('expired', $this->lastReply());
        $this->share('+85512345678', userId: 888, telegramId: 888);
        $this->assertStringContainsString('Get code on Telegram', $this->lastReply());
        $this->assertDatabaseCount('phone_otps', 0);
    }

    public function test_a_verified_number_gets_no_new_code(): void
    {
        User::where('phone', self::PHONE)->update(['phone_verified_at' => now()]);
        $this->start($this->link());
        $this->share('+85512345678');

        $this->assertStringContainsString('already verified', $this->lastReply());
        $this->assertDatabaseCount('phone_otps', 0);
    }

    public function test_without_a_bot_the_app_is_told_to_use_sms(): void
    {
        config(['services.telegram.bot_token' => null]);

        $this->postJson('/api/v1/auth/farmer/telegram-code', ['phone' => self::PHONE])
            ->assertStatus(503);
    }

    public function test_the_phone_must_be_international(): void
    {
        $this->postJson('/api/v1/auth/farmer/telegram-code', ['phone' => '012345678'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('phone');
    }
}
