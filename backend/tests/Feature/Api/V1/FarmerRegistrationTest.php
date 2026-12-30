<?php

namespace Tests\Feature\Api\V1;

use App\Models\Farmer;
use App\Models\User;
use App\Services\Sms\SmsSender;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Fakes\FakeSmsSender;
use Tests\TestCase;

class FarmerRegistrationTest extends TestCase
{
    use RefreshDatabase;

    private const PHONE = '+85512345678';

    private const PASSWORD = 'Fresh2026!';

    private FakeSmsSender $sms;

    protected function setUp(): void
    {
        parent::setUp();
        $this->sms = new FakeSmsSender;
        $this->app->instance(SmsSender::class, $this->sms);
    }

    private function register(array $overrides = [])
    {
        return $this->postJson('/api/v1/auth/farmer/register', $overrides + [
            'name' => 'Sokha Chea',
            'phone' => self::PHONE,
            'password' => self::PASSWORD,
            'password_confirmation' => self::PASSWORD,
        ]);
    }

    private function verify(?string $code = null)
    {
        return $this->postJson('/api/v1/auth/farmer/verify-otp', [
            'phone' => self::PHONE,
            'otp' => $code ?? $this->sms->lastCode(self::PHONE),
            'device_name' => 'test phone',
        ]);
    }

    public function test_register_creates_an_unverified_farmer_and_texts_a_code(): void
    {
        $this->register(['phone' => '+855 12 345 678'])
            ->assertCreated()
            ->assertJsonPath('phone', self::PHONE)
            ->assertJsonPath('verification_required', true)
            ->assertJsonPath('resend_in', 60)
            ->assertJsonPath('expires_in', 300)
            ->assertJsonMissingPath('token');

        $user = User::firstWhere('phone', self::PHONE);
        $this->assertNull($user->phone_verified_at);
        $this->assertNull($user->email);
        $this->assertSame('Sokha Chea', $user->farmer->name);
        $this->assertNull($user->farmer->province);
        $this->assertMatchesRegularExpression('/^\d{6}$/', $this->sms->lastCode(self::PHONE));
    }

    public function test_the_code_verifies_the_phone_and_signs_in(): void
    {
        $this->register();

        $this->verify()
            ->assertOk()
            ->assertJsonPath('user.account_type', 'farmer')
            ->assertJsonPath('user.phone', self::PHONE)
            ->assertJsonPath('is_new_user', true)
            ->assertJsonStructure(['token']);

        $this->assertNotNull(User::firstWhere('phone', self::PHONE)->phone_verified_at);

        // A code works once.
        $this->verify($this->sms->lastCode(self::PHONE))->assertUnprocessable()->assertJsonPath('error', 'otp_invalid');

        // Now the farmer can sign in.
        $this->postJson('/api/v1/auth/farmer/login', ['phone' => self::PHONE, 'password' => self::PASSWORD])
            ->assertOk();
    }

    public function test_a_wrong_code_counts_down_and_locks(): void
    {
        $this->register();
        $wrong = $this->sms->lastCode(self::PHONE) === '000000' ? '111111' : '000000';

        $this->verify($wrong)->assertUnprocessable()
            ->assertJsonPath('error', 'otp_incorrect')
            ->assertJsonPath('attempts_left', 4);

        for ($i = 0; $i < 3; $i++) {
            $this->verify($wrong);
        }
        $this->verify($wrong)->assertTooManyRequests()->assertJsonPath('error', 'otp_locked');
        $this->verify()->assertTooManyRequests()->assertJsonPath('error', 'otp_locked');
    }

    public function test_an_expired_code_is_refused(): void
    {
        $this->register();
        $this->travel(6)->minutes();

        $this->verify()->assertStatus(410)->assertJsonPath('error', 'otp_expired');
    }

    public function test_resend_waits_a_minute_then_sends_a_new_code(): void
    {
        $this->register();
        $first = $this->sms->lastCode(self::PHONE);

        $this->postJson('/api/v1/auth/farmer/resend-otp', ['phone' => self::PHONE])
            ->assertTooManyRequests()
            ->assertJsonPath('error', 'otp_resend_too_soon');

        $this->travel(61)->seconds();
        $this->postJson('/api/v1/auth/farmer/resend-otp', ['phone' => self::PHONE])->assertOk();

        $this->assertCount(2, $this->sms->sent);
        if ($first !== $this->sms->lastCode(self::PHONE)) {
            $this->verify($first)->assertUnprocessable();
        }
        $this->verify()->assertOk();
    }

    public function test_resend_for_an_unknown_number_looks_the_same(): void
    {
        $this->postJson('/api/v1/auth/farmer/resend-otp', ['phone' => '+85599999999'])
            ->assertOk()
            ->assertJsonPath('resend_in', 60);

        $this->assertSame([], $this->sms->sent);
    }

    public function test_a_number_with_an_account_cannot_register_again(): void
    {
        User::factory()->create(['phone' => self::PHONE, 'phone_verified_at' => now()]);

        $this->register()->assertUnprocessable()->assertJsonValidationErrors([
            'phone' => 'An account with this phone number already exists. Sign in instead.',
        ]);
        $this->assertSame([], $this->sms->sent);
    }

    public function test_an_abandoned_sign_up_can_be_started_again(): void
    {
        $this->register();
        $this->travel(61)->seconds();

        $this->register(['name' => 'Sokha Farm', 'password' => 'Better2026!', 'password_confirmation' => 'Better2026!'])
            ->assertCreated();

        $this->assertSame(1, User::where('phone', self::PHONE)->count());
        $this->assertSame(1, Farmer::count());
        $this->verify()->assertOk()->assertJsonPath('user.name', 'Sokha Farm');
    }

    public function test_an_unverified_farmer_is_asked_for_the_code_at_sign_in(): void
    {
        $this->register();
        $this->travel(61)->seconds();

        $this->postJson('/api/v1/auth/farmer/login', ['phone' => self::PHONE, 'password' => self::PASSWORD])
            ->assertForbidden()
            ->assertJsonPath('error', 'phone_not_verified')
            ->assertJsonPath('phone', self::PHONE)
            ->assertJsonPath('resend_in', 60)
            ->assertJsonMissingPath('token');

        $this->assertCount(2, $this->sms->sent);
        $this->verify()->assertOk();
    }

    public function test_register_validates_its_fields(): void
    {
        $this->register(['name' => 'S', 'phone' => '012345678', 'password' => 'weak', 'password_confirmation' => 'other'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['name', 'phone', 'password']);

        $this->assertSame(0, User::count());
    }
}
