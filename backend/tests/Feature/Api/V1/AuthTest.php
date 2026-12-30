<?php

namespace Tests\Feature\Api\V1;

use App\Mail\OtpMail;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    private const PASSWORD = 'Fresh2026!';

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
    }

    private function register(array $overrides = [])
    {
        return $this->postJson('/api/v1/auth/register', $overrides + [
            'name' => 'Dara Sok',
            'email' => 'dara@gmail.com',
            'password' => self::PASSWORD,
            'password_confirmation' => self::PASSWORD,
        ]);
    }

    public function test_register_creates_an_unverified_account_and_emails_a_code(): void
    {
        $this->register(['email' => ' Dara@Gmail.com '])
            ->assertCreated()
            ->assertJsonPath('email', 'dara@gmail.com')
            ->assertJsonPath('verification_required', true)
            ->assertJsonPath('resend_in', 60)
            ->assertJsonPath('expires_in', 300)
            ->assertJsonMissingPath('token');

        $user = User::firstWhere('email', 'dara@gmail.com');
        $this->assertNull($user->email_verified_at);
        $this->assertNotSame(self::PASSWORD, $user->password);
        Mail::assertSent(OtpMail::class, fn (OtpMail $m) => $m->hasTo('dara@gmail.com')
            && preg_match('/^\d{6}$/', $m->code) === 1);
    }

    public function test_register_rejects_an_invalid_email(): void
    {
        $this->register(['email' => 'not-an-email'])->assertUnprocessable()->assertJsonValidationErrors('email');
        Mail::assertNothingSent();
    }

    public function test_register_rejects_an_existing_email(): void
    {
        User::factory()->create(['email' => 'dara@gmail.com']);

        $this->register(['email' => 'DARA@gmail.com'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['email' => 'already exists']);
        $this->assertSame(1, User::count());
    }

    public function test_register_rejects_a_weak_password(): void
    {
        foreach (['short1A', 'alllowercase1', 'ALLUPPERCASE1', 'NoNumbersHere'] as $weak) {
            $this->register(['password' => $weak, 'password_confirmation' => $weak])
                ->assertUnprocessable()
                ->assertJsonValidationErrors('password');
        }
        $this->assertSame(0, User::count());
    }

    public function test_register_rejects_mismatched_passwords(): void
    {
        $this->register(['password_confirmation' => 'Different2026!'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('password');
    }

    public function test_register_leaves_no_account_when_the_email_cannot_be_sent(): void
    {
        Mail::shouldReceive('to')->andThrow(new \RuntimeException('SMTP down'));

        $this->register()->assertServerError();
        $this->assertSame(0, User::count());
    }

    public function test_verified_user_can_log_in_and_fetch_profile(): void
    {
        User::factory()->create(['email' => 'dara@gmail.com', 'password' => self::PASSWORD]);

        $token = $this->postJson('/api/v1/auth/login', [
            'email' => 'Dara@gmail.com',
            'password' => self::PASSWORD,
        ])->assertOk()->json('token');

        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.email', 'dara@gmail.com')
            ->assertJsonPath('data.email_verified', true)
            ->assertJsonPath('data.has_password', true);
    }

    public function test_login_fails_with_wrong_password(): void
    {
        User::factory()->create(['email' => 'dara@gmail.com']);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'dara@gmail.com',
            'password' => 'wrong',
        ])->assertUnprocessable()->assertJsonValidationErrors('email');
    }

    public function test_unverified_user_cannot_log_in_and_gets_a_new_code(): void
    {
        User::factory()->unverified()->create(['email' => 'dara@gmail.com', 'password' => self::PASSWORD]);

        $this->postJson('/api/v1/auth/login', ['email' => 'dara@gmail.com', 'password' => self::PASSWORD])
            ->assertForbidden()
            ->assertJsonPath('error', 'email_not_verified')
            ->assertJsonPath('email', 'dara@gmail.com')
            ->assertJsonMissingPath('token');

        Mail::assertSent(OtpMail::class, 1);
    }

    public function test_unverified_login_with_wrong_password_reveals_nothing(): void
    {
        User::factory()->unverified()->create(['email' => 'dara@gmail.com', 'password' => self::PASSWORD]);

        $this->postJson('/api/v1/auth/login', ['email' => 'dara@gmail.com', 'password' => 'Wrong2026!'])
            ->assertUnprocessable();
        Mail::assertNothingSent();
    }

    public function test_profile_requires_a_token(): void
    {
        $this->getJson('/api/v1/auth/me')->assertUnauthorized();
    }

    public function test_logout_revokes_the_token(): void
    {
        $user = User::factory()->create();
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)->postJson('/api/v1/auth/logout')->assertNoContent();

        $this->assertDatabaseCount('personal_access_tokens', 0);
    }

    public function test_login_is_rate_limited(): void
    {
        User::factory()->create(['email' => 'dara@gmail.com']);

        for ($i = 0; $i < 6; $i++) {
            $this->postJson('/api/v1/auth/login', ['email' => 'dara@gmail.com', 'password' => 'wrong'])->assertUnprocessable();
        }
        $this->postJson('/api/v1/auth/login', ['email' => 'dara@gmail.com', 'password' => 'wrong'])->assertTooManyRequests();
    }
}
