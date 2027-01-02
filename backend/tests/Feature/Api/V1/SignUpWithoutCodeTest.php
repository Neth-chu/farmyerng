<?php

namespace Tests\Feature\Api\V1;

use App\Models\User;
use App\Services\Sms\SmsSender;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Tests\Fakes\FakeSmsSender;
use Tests\TestCase;

/** AUTH_OTP_REQUIRED=false: accounts work straight away, without a code. */
class SignUpWithoutCodeTest extends TestCase
{
    use RefreshDatabase;

    private const PHONE = '+85512345678';

    private const PASSWORD = 'Fresh2026!';

    private FakeSmsSender $sms;

    protected function setUp(): void
    {
        parent::setUp();
        config(['auth.otp.required' => false]);
        Mail::fake();
        $this->sms = new FakeSmsSender;
        $this->app->instance(SmsSender::class, $this->sms);
    }

    private function registerCustomer()
    {
        return $this->postJson('/api/v1/auth/register', [
            'name' => 'Dara Sok', 'email' => 'dara@gmail.com',
            'password' => self::PASSWORD, 'password_confirmation' => self::PASSWORD,
        ]);
    }

    private function registerFarmer(string $password = self::PASSWORD)
    {
        return $this->postJson('/api/v1/auth/farmer/register', [
            'name' => 'Sokha Chea', 'phone' => self::PHONE,
            'password' => $password, 'password_confirmation' => $password,
        ]);
    }

    public function test_a_customer_is_signed_in_without_a_code(): void
    {
        $token = $this->registerCustomer()
            ->assertCreated()
            ->assertJsonPath('verification_required', false)
            ->assertJsonPath('user.account_type', 'customer')
            ->assertJsonPath('is_new_user', true)
            ->json('token');

        Mail::assertNothingOutgoing();
        $this->assertNull(User::first()->email_verified_at); // still to be confirmed later
        $this->withToken($token)->getJson('/api/v1/auth/me')->assertOk();
        $this->postJson('/api/v1/auth/login', ['email' => 'dara@gmail.com', 'password' => self::PASSWORD])->assertOk();
    }

    public function test_a_farmer_is_signed_in_without_a_code(): void
    {
        $token = $this->registerFarmer()
            ->assertCreated()
            ->assertJsonPath('verification_required', false)
            ->assertJsonPath('user.account_type', 'farmer')
            ->json('token');

        $this->assertSame([], $this->sms->sent);
        $this->assertNull(User::first()->phone_verified_at);
        $this->withToken($token)->getJson('/api/v1/farmer/products')->assertOk();
        $this->postJson('/api/v1/auth/farmer/login', ['phone' => self::PHONE, 'password' => self::PASSWORD])->assertOk();
    }

    public function test_signing_up_again_cannot_take_over_an_account(): void
    {
        $this->registerFarmer()->assertCreated();
        $this->registerFarmer('Stolen2026!')->assertUnprocessable()->assertJsonValidationErrors('phone');

        // Nor after codes are turned back on.
        config(['auth.otp.required' => true]);
        $this->registerFarmer('Stolen2026!')->assertUnprocessable()->assertJsonValidationErrors('phone');

        config(['auth.otp.required' => false]);
        $this->postJson('/api/v1/auth/farmer/login', ['phone' => self::PHONE, 'password' => self::PASSWORD])->assertOk();
    }

    public function test_accounts_confirm_with_a_code_once_codes_are_back_on(): void
    {
        $this->registerFarmer();
        config(['auth.otp.required' => true]);

        $this->postJson('/api/v1/auth/farmer/login', ['phone' => self::PHONE, 'password' => self::PASSWORD])
            ->assertForbidden()->assertJsonPath('error', 'phone_not_verified');
        $this->postJson('/api/v1/auth/farmer/verify-otp', ['phone' => self::PHONE, 'otp' => $this->sms->lastCode(self::PHONE)])
            ->assertOk();
    }
}
