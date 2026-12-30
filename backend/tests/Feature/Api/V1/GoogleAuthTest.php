<?php

namespace Tests\Feature\Api\V1;

use App\Models\User;
use App\Services\Google\GoogleIdTokenVerifier;
use Firebase\JWT\JWT;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Factory as HttpFactory;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

/**
 * Tokens here are real RS256 JWTs signed with a test key whose public half is
 * served as Google's key set, so the production verification code runs as is.
 */
class GoogleAuthTest extends TestCase
{
    use RefreshDatabase;

    private const CLIENT_ID = 'web-client.apps.googleusercontent.com';

    private string $privateKey = '';

    protected function setUp(): void
    {
        parent::setUp();
        config(['services.google.client_ids' => [self::CLIENT_ID]]);
        Cache::flush();

        // Throwaway key pairs made only for these tests.
        $this->privateKey = file_get_contents(base_path('tests/Fixtures/google-test-key.pem'));
        $rsa = openssl_pkey_get_details(openssl_pkey_get_private($this->privateKey))['rsa'];
        $b64 = fn (string $v) => rtrim(strtr(base64_encode($v), '+/', '-_'), '=');

        Http::fake([GoogleIdTokenVerifier::CERTS_URL => Http::response(
            ['keys' => [['kty' => 'RSA', 'alg' => 'RS256', 'use' => 'sig', 'kid' => 'test-kid', 'n' => $b64($rsa['n']), 'e' => $b64($rsa['e'])]]],
            200,
            ['Cache-Control' => 'public, max-age=3600'],
        )]);
    }

    private function token(array $claims = [], ?string $key = null): string
    {
        return JWT::encode($claims + [
            'iss' => 'https://accounts.google.com',
            'aud' => self::CLIENT_ID,
            'sub' => '1234567890',
            'email' => 'Dara@Gmail.com',
            'email_verified' => true,
            'name' => 'Dara Sok',
            'picture' => 'https://lh3.googleusercontent.com/a/photo',
            'iat' => time(),
            'exp' => time() + 3600,
        ], $key ?? $this->privateKey, 'RS256', 'test-kid');
    }

    private function signIn(string $token)
    {
        return $this->postJson('/api/v1/auth/google', ['id_token' => $token, 'device_name' => 'Pixel']);
    }

    public function test_new_google_user_gets_an_account_and_token(): void
    {
        $token = $this->signIn($this->token())
            ->assertOk()
            ->assertJsonPath('is_new_user', true)
            ->assertJsonPath('user.name', 'Dara Sok')
            ->assertJsonPath('user.email', 'dara@gmail.com')
            ->assertJsonPath('user.avatar', 'https://lh3.googleusercontent.com/a/photo')
            ->assertJsonPath('user.email_verified', true)
            ->assertJsonPath('user.has_password', false)
            ->assertJsonPath('user.google_linked', true)
            ->json('token');

        $this->withToken($token)->getJson('/api/v1/auth/me')->assertOk()->assertJsonPath('data.email', 'dara@gmail.com');
        $this->assertDatabaseHas('users', ['google_id' => '1234567890']);
    }

    public function test_existing_google_user_signs_in_to_the_same_account(): void
    {
        $this->signIn($this->token())->assertOk();
        $this->signIn($this->token(['name' => 'Changed']))->assertOk()->assertJsonPath('is_new_user', false);

        $this->assertSame(1, User::count());
    }

    public function test_google_links_to_an_existing_email_account(): void
    {
        $user = User::factory()->unverified()->create(['email' => 'dara@gmail.com', 'name' => 'Dara']);

        $this->signIn($this->token())->assertOk()->assertJsonPath('is_new_user', false)->assertJsonPath('user.id', $user->id);

        $user->refresh();
        $this->assertSame('1234567890', $user->google_id);
        $this->assertNotNull($user->email_verified_at);
        $this->assertSame('Dara', $user->name);
    }

    public function test_invalid_tokens_are_rejected(): void
    {
        $otherKey = file_get_contents(base_path('tests/Fixtures/other-test-key.pem'));

        $bad = [
            'garbage' => 'not.a.jwt',
            'wrong signature' => $this->token([], $otherKey),
            'wrong audience' => $this->token(['aud' => 'someone-else.apps.googleusercontent.com']),
            'wrong issuer' => $this->token(['iss' => 'https://evil.example.com']),
            'expired' => $this->token(['exp' => time() - 3600, 'iat' => time() - 7200]),
        ];

        foreach ($bad as $case => $token) {
            $this->signIn($token)->assertUnauthorized()->assertJsonPath('error', 'google_token_invalid');
        }
        $this->assertSame(0, User::count());
    }

    public function test_unverified_google_email_is_rejected(): void
    {
        $this->signIn($this->token(['email_verified' => false]))
            ->assertForbidden()
            ->assertJsonPath('error', 'google_email_unverified');
    }

    public function test_google_not_configured(): void
    {
        config(['services.google.client_ids' => []]);

        $this->signIn($this->token())->assertStatus(503)->assertJsonPath('error', 'google_not_configured');
    }

    public function test_google_unreachable(): void
    {
        // setUp's fake would win; start from a clean HTTP client.
        Http::swap(new HttpFactory);
        Http::fake([GoogleIdTokenVerifier::CERTS_URL => fn () => throw new ConnectionException('offline')]);

        $this->signIn($this->token())->assertStatus(503)->assertJsonPath('error', 'google_unreachable');
    }

    public function test_id_token_is_required(): void
    {
        $this->postJson('/api/v1/auth/google', [])->assertUnprocessable()->assertJsonValidationErrors('id_token');
    }
}
