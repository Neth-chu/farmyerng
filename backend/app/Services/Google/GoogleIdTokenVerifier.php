<?php

namespace App\Services\Google;

use App\Exceptions\AuthFlowException;
use Firebase\JWT\JWK;
use Firebase\JWT\JWT;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Verifies a Google ID token the way Google documents it: RS256 signature
 * against Google's published keys, issuer, audience (our client ids) and
 * expiry. https://developers.google.com/identity/gsi/web/guides/verify-google-id-token
 */
class GoogleIdTokenVerifier
{
    public const CERTS_URL = 'https://www.googleapis.com/oauth2/v3/certs';

    private const ISSUERS = ['accounts.google.com', 'https://accounts.google.com'];

    public function isConfigured(): bool
    {
        return config('services.google.client_ids') !== [];
    }

    /**
     * @return array{sub: string, email: string, email_verified: bool, name: ?string, picture: ?string}
     *
     * @throws AuthFlowException
     */
    public function verify(string $idToken): array
    {
        if (! $this->isConfigured()) {
            throw new AuthFlowException('Google sign-in is not available right now.', 'google_not_configured', 503);
        }

        try {
            JWT::$leeway = 60;
            $claims = (array) JWT::decode($idToken, JWK::parseKeySet($this->keys(), 'RS256'));
        } catch (AuthFlowException $e) {
            throw $e;
        } catch (Throwable $e) {
            Log::info('Rejected Google ID token', ['reason' => $e->getMessage()]);

            throw $this->invalid();
        }

        $audience = (array) ($claims['aud'] ?? []);
        if (! in_array($claims['iss'] ?? null, self::ISSUERS, true)
            || array_intersect($audience, config('services.google.client_ids')) === []
            || empty($claims['sub'])
            || empty($claims['email'])) {
            throw $this->invalid();
        }

        return [
            'sub' => (string) $claims['sub'],
            'email' => strtolower((string) $claims['email']),
            'email_verified' => filter_var($claims['email_verified'] ?? false, FILTER_VALIDATE_BOOL),
            'name' => $claims['name'] ?? null,
            'picture' => $claims['picture'] ?? null,
        ];
    }

    /** Google's signing keys, cached for as long as Google allows. */
    private function keys(): array
    {
        $cached = Cache::get('google.id_token_certs');
        if (is_array($cached)) {
            return $cached;
        }

        try {
            $response = Http::timeout(10)->get(self::CERTS_URL);
        } catch (Throwable) {
            throw new AuthFlowException('Could not reach Google. Please try again.', 'google_unreachable', 503);
        }
        if (! $response->successful() || ! is_array($response->json('keys'))) {
            throw new AuthFlowException('Could not reach Google. Please try again.', 'google_unreachable', 503);
        }

        preg_match('/max-age=(\d+)/', (string) $response->header('Cache-Control'), $m);
        $keys = $response->json();
        Cache::put('google.id_token_certs', $keys, now()->addSeconds((int) ($m[1] ?? 3600)));

        return $keys;
    }

    private function invalid(): AuthFlowException
    {
        return new AuthFlowException('Google sign-in failed. Please try again.', 'google_token_invalid', 401);
    }
}
