<?php

namespace Tests\Feature\Api\V1;

use App\Mail\OtpMail;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class PasswordResetTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
        $this->user = User::factory()->create(['email' => 'dara@gmail.com', 'password' => 'OldPass2026']);
    }

    private function requestCode(): string
    {
        $this->postJson('/api/v1/auth/forgot-password', ['email' => 'dara@gmail.com'])
            ->assertOk()
            ->assertJsonPath('resend_in', 60);

        $code = null;
        Mail::assertSent(OtpMail::class, function (OtpMail $m) use (&$code) {
            $code = $m->code;

            return $m->purpose === 'reset_password' && $m->hasTo('dara@gmail.com');
        });

        return $code;
    }

    private function verifyCode(string $otp)
    {
        return $this->postJson('/api/v1/auth/verify-reset-otp', ['email' => 'dara@gmail.com', 'otp' => $otp]);
    }

    private function reset(string $token, string $password = 'NewPass2026')
    {
        return $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'dara@gmail.com',
            'reset_token' => $token,
            'password' => $password,
            'password_confirmation' => $password,
        ]);
    }

    public function test_full_reset_then_login_with_the_new_password(): void
    {
        $oldToken = $this->user->createToken('old phone')->plainTextToken;
        $code = $this->requestCode();

        $resetToken = $this->verifyCode($code)->assertOk()->assertJsonPath('expires_in', 600)->json('reset_token');
        $this->reset($resetToken)->assertOk();

        $this->postJson('/api/v1/auth/login', ['email' => 'dara@gmail.com', 'password' => 'OldPass2026'])->assertUnprocessable();
        $this->postJson('/api/v1/auth/login', ['email' => 'dara@gmail.com', 'password' => 'NewPass2026'])->assertOk();

        // Other devices are signed out.
        $this->app['auth']->forgetGuards();
        $this->withToken($oldToken)->getJson('/api/v1/auth/me')->assertUnauthorized();

        // The reset token works once.
        $this->reset($resetToken, 'Another2026')->assertUnprocessable()->assertJsonPath('error', 'reset_token_invalid');
    }

    public function test_incorrect_code_is_rejected(): void
    {
        $code = $this->requestCode();
        $wrong = $code === '000000' ? '111111' : '000000';

        $this->verifyCode($wrong)->assertUnprocessable()->assertJsonPath('error', 'otp_incorrect');
    }

    public function test_expired_code_is_rejected(): void
    {
        $code = $this->requestCode();
        $this->travel(301)->seconds();

        $this->verifyCode($code)->assertStatus(410)->assertJsonPath('error', 'otp_expired');
    }

    public function test_reset_token_expires_after_ten_minutes(): void
    {
        $token = $this->verifyCode($this->requestCode())->json('reset_token');
        $this->travel(11)->minutes();

        $this->reset($token)->assertUnprocessable()->assertJsonPath('error', 'reset_token_invalid');
    }

    public function test_reset_needs_a_valid_token_and_strong_password(): void
    {
        $this->requestCode();

        $this->reset(str_repeat('x', 64))->assertUnprocessable()->assertJsonPath('error', 'reset_token_invalid');
        $this->reset(str_repeat('x', 64), 'weak')->assertUnprocessable()->assertJsonValidationErrors('password');
    }

    public function test_unregistered_email_gets_the_same_answer_and_no_email(): void
    {
        $this->postJson('/api/v1/auth/forgot-password', ['email' => 'nobody@gmail.com'])
            ->assertOk()
            ->assertJsonPath('message', 'If an account uses this email, we have sent it a reset code.');

        Mail::assertNothingSent();
    }
}
