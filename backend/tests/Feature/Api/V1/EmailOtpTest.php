<?php

namespace Tests\Feature\Api\V1;

use App\Mail\OtpMail;
use App\Models\EmailOtp;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class EmailOtpTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
    }

    /** Registers dara@gmail.com and returns the emailed code. */
    private function registerAndGetCode(): string
    {
        $this->postJson('/api/v1/auth/register', [
            'name' => 'Dara Sok',
            'email' => 'dara@gmail.com',
            'password' => 'Fresh2026!',
            'password_confirmation' => 'Fresh2026!',
        ])->assertCreated();

        return $this->lastCode();
    }

    private function lastCode(): string
    {
        $code = null;
        Mail::assertSent(OtpMail::class, function (OtpMail $m) use (&$code) {
            $code = $m->code;

            return true;
        });

        return $code;
    }

    private function verify(string $otp, string $email = 'dara@gmail.com')
    {
        return $this->postJson('/api/v1/auth/verify-otp', ['email' => $email, 'otp' => $otp, 'device_name' => 'Pixel']);
    }

    private function wrong(string $code): string
    {
        return str_pad((string) (((int) $code + 1) % 1_000_000), 6, '0', STR_PAD_LEFT);
    }

    public function test_correct_code_verifies_the_email_and_signs_in(): void
    {
        $code = $this->registerAndGetCode();

        $token = $this->verify($code)
            ->assertOk()
            ->assertJsonPath('user.email', 'dara@gmail.com')
            ->assertJsonPath('user.email_verified', true)
            ->json('token');

        $this->withToken($token)->getJson('/api/v1/auth/me')->assertOk();
        $this->assertNotNull(User::first()->email_verified_at);

        // One use only.
        $this->verify($code)->assertUnprocessable()->assertJsonPath('error', 'otp_invalid');
    }

    public function test_codes_are_stored_hashed(): void
    {
        $code = $this->registerAndGetCode();
        $otp = EmailOtp::first();

        $this->assertNotSame($code, $otp->otp_hash);
        $this->assertSame(64, strlen($otp->otp_hash));
        $this->assertSame(EmailOtp::VERIFY_EMAIL, $otp->purpose);
        $this->assertEqualsWithDelta(now()->addMinutes(5)->timestamp, $otp->expires_at->timestamp, 2);
    }

    public function test_incorrect_code_is_rejected_with_attempts_left(): void
    {
        $code = $this->registerAndGetCode();

        $this->verify($this->wrong($code))
            ->assertUnprocessable()
            ->assertJsonPath('error', 'otp_incorrect')
            ->assertJsonPath('attempts_left', 4);
        $this->assertNull(User::first()->email_verified_at);
    }

    public function test_five_wrong_codes_lock_the_code(): void
    {
        $code = $this->registerAndGetCode();

        for ($i = 4; $i >= 1; $i--) {
            $this->verify($this->wrong($code))->assertJsonPath('attempts_left', $i);
        }
        $this->verify($this->wrong($code))->assertTooManyRequests()->assertJsonPath('error', 'otp_locked');

        // Even the right code no longer works.
        $this->verify($code)->assertTooManyRequests()->assertJsonPath('error', 'otp_locked');
        $this->assertNull(User::first()->email_verified_at);
    }

    public function test_expired_code_is_rejected(): void
    {
        $code = $this->registerAndGetCode();

        $this->travel(5)->minutes();
        $this->travel(1)->seconds();

        $this->verify($code)->assertStatus(410)->assertJsonPath('error', 'otp_expired');
    }

    public function test_resend_waits_60_seconds_and_replaces_the_old_code(): void
    {
        $first = $this->registerAndGetCode();

        $this->postJson('/api/v1/auth/resend-otp', ['email' => 'dara@gmail.com'])
            ->assertTooManyRequests()
            ->assertJsonPath('error', 'otp_resend_too_soon')
            ->assertJsonPath('retry_after', 60);

        $this->travel(61)->seconds();
        $this->postJson('/api/v1/auth/resend-otp', ['email' => 'dara@gmail.com'])
            ->assertOk()
            ->assertJsonPath('resend_in', 60);
        Mail::assertSent(OtpMail::class, 2);

        $codes = [];
        Mail::assertSent(OtpMail::class, function (OtpMail $m) use (&$codes) {
            $codes[] = $m->code;

            return true;
        });
        $second = end($codes);

        if ($first !== $second) {
            $this->verify($first)->assertUnprocessable();
        }
        $this->verify($second)->assertOk();
    }

    public function test_send_otp_for_an_unregistered_email_sends_nothing_but_looks_the_same(): void
    {
        $this->postJson('/api/v1/auth/send-otp', ['email' => 'nobody@gmail.com'])
            ->assertOk()
            ->assertJsonPath('message', 'If this email needs a code, we have sent one.');

        Mail::assertNothingSent();
        $this->verify('123456', 'nobody@gmail.com')->assertUnprocessable()->assertJsonPath('error', 'otp_invalid');
    }

    public function test_verified_accounts_are_not_sent_verification_codes(): void
    {
        User::factory()->create(['email' => 'dara@gmail.com']);

        $this->postJson('/api/v1/auth/send-otp', ['email' => 'dara@gmail.com'])->assertOk();
        Mail::assertNothingSent();
    }

    public function test_code_must_be_six_digits(): void
    {
        $this->verify('12345')->assertUnprocessable()->assertJsonValidationErrors('otp');
        $this->verify('abcdef')->assertUnprocessable()->assertJsonValidationErrors('otp');
    }
}
