<?php

namespace App\Services;

use App\Exceptions\AuthFlowException;
use App\Models\EmailOtp;
use App\Models\PhoneOtp;
use App\Models\User;
use App\Services\Google\GoogleIdTokenVerifier;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/**
 * Sign-up, sign-in and password recovery for the mobile app. Successful
 * sign-ins return a Sanctum token.
 */
class AuthService
{
    public function __construct(
        private readonly EmailOtpService $otps,
        private readonly PhoneOtpService $phoneOtps,
        private readonly GoogleIdTokenVerifier $google,
    ) {}

    /**
     * Creates an unverified account and emails it a verification code
     * (no code while auth.otp.required is off).
     *
     * @param  array{name: string, email: string, password: string}  $data
     */
    public function register(array $data): User
    {
        // If the email can't be sent, don't leave a half-made account behind.
        return DB::transaction(function () use ($data) {
            $user = User::create($data);
            if ($this->codesRequired()) {
                $this->otps->send($user, EmailOtp::VERIFY_EMAIL);
            }

            return $user;
        });
    }

    /**
     * @return array{user: User, token: string}
     *
     * @throws ValidationException|AuthFlowException
     */
    public function login(string $email, string $password, ?string $deviceName = null): array
    {
        $user = User::where('email', $email)->first();

        if (! $user || ! $user->password || ! Hash::check($password, $user->password)) {
            throw ValidationException::withMessages([
                'email' => __('auth.failed'),
            ]);
        }

        if ($this->codesRequired() && ! $user->hasVerifiedEmail()) {
            // Send a code now so the app can go straight to the code screen.
            if ($this->otps->secondsUntilResend($email, EmailOtp::VERIFY_EMAIL) === 0) {
                $this->otps->send($user, EmailOtp::VERIFY_EMAIL);
            }

            throw new AuthFlowException(
                'Please verify your email address first. We sent you a code.',
                'email_not_verified',
                403,
                ['email' => $user->email, 'resend_in' => $this->otps->secondsUntilResend($email, EmailOtp::VERIFY_EMAIL)],
            );
        }

        return ['user' => $user, 'token' => $this->issueToken($user, $deviceName)];
    }

    /**
     * Signs a farmer in with their phone number. Customer accounts are
     * refused with `wrong_account_type`, so the app can send them to the
     * customer sign-in instead.
     *
     * @return array{user: User, token: string}
     *
     * @throws ValidationException|AuthFlowException
     */
    public function loginFarmer(string $phone, string $password, ?string $deviceName = null): array
    {
        $user = User::with('farmer')->where('phone', $phone)->first();

        if (! $user || ! $user->password || ! Hash::check($password, $user->password)) {
            throw ValidationException::withMessages([
                'phone' => 'Phone number or password is incorrect.',
            ]);
        }

        if (! $user->isFarmer()) {
            throw new AuthFlowException(
                'This phone number belongs to a customer account.',
                'wrong_account_type',
                403,
                ['account_type' => 'customer'],
            );
        }

        if ($this->codesRequired() && $user->phone_verified_at === null) {
            // Text a code now so the app can go straight to the code screen.
            if ($this->phoneOtps->secondsUntilResend($phone, PhoneOtp::VERIFY_PHONE) === 0) {
                $this->phoneOtps->send($user, PhoneOtp::VERIFY_PHONE);
            }

            throw new AuthFlowException(
                'Please verify your phone number first. We sent you a code.',
                'phone_not_verified',
                403,
                ['phone' => $phone, 'resend_in' => $this->phoneOtps->secondsUntilResend($phone, PhoneOtp::VERIFY_PHONE)],
            );
        }

        return ['user' => $user, 'token' => $this->issueToken($user, $deviceName)];
    }

    /**
     * Creates a farmer account with an unverified phone and a farm profile,
     * then texts a code. Signing up again with a number that was never
     * verified replaces those details, so an abandoned sign-up does not
     * block the number. That needs the code as proof, so an account that
     * was ever signed in, or any while codes are off, is never replaced.
     *
     * @param  array{name: string, phone: string, password: string}  $data
     *
     * @throws ValidationException when the number already has an account
     * @throws AuthFlowException when a code was sent too recently
     */
    public function registerFarmer(array $data): User
    {
        return DB::transaction(function () use ($data) {
            $user = User::where('phone', $data['phone'])->first();

            $abandoned = $user
                && $this->codesRequired()
                && $user->phone_verified_at === null
                && $user->isFarmer()
                && $user->tokens()->doesntExist()
                && $user->farmer->products()->doesntExist();

            if ($user && ! $abandoned) {
                throw ValidationException::withMessages([
                    'phone' => 'An account with this phone number already exists. Sign in instead.',
                ]);
            }

            $user ??= new User;
            $user->fill($data)->save();
            $user->farmer()->firstOrCreate([], ['name' => $data['name']])->update(['name' => $data['name']]);

            if ($this->codesRequired()) {
                $this->phoneOtps->send($user, PhoneOtp::VERIFY_PHONE);
            }

            return $user;
        });
    }

    /**
     * Confirms a new farmer's phone and signs them in.
     *
     * @return array{user: User, token: string}
     *
     * @throws AuthFlowException
     */
    public function verifyFarmerPhone(string $phone, string $code, ?string $deviceName = null): array
    {
        $otp = $this->phoneOtps->verify($phone, PhoneOtp::VERIFY_PHONE, $code);
        $user = $otp->user;
        $user->forceFill(['phone_verified_at' => now()])->save();

        return ['user' => $user->load('farmer'), 'token' => $this->issueToken($user, $deviceName)];
    }

    /**
     * Texts a new code. Unknown or already verified numbers get the same
     * answer, so the API does not reveal who has an account.
     *
     * @return int seconds until another code may be requested
     *
     * @throws AuthFlowException when asked again too soon
     */
    public function sendFarmerCode(string $phone): int
    {
        $user = User::where('phone', $phone)->whereNull('phone_verified_at')->first();

        if ($user) {
            $this->phoneOtps->send($user, PhoneOtp::VERIFY_PHONE);
        }

        return config('auth.otp.resend_after');
    }

    /**
     * Signs in with a Google ID token, creating or linking the account.
     *
     * @return array{user: User, token: string, is_new_user: bool}
     *
     * @throws AuthFlowException
     */
    public function loginWithGoogle(string $idToken, ?string $deviceName = null): array
    {
        $google = $this->google->verify($idToken);

        if (! $google['email_verified']) {
            throw new AuthFlowException('This Google account’s email is not verified.', 'google_email_unverified', 403);
        }

        [$user, $isNew] = DB::transaction(function () use ($google) {
            $user = User::where('google_id', $google['sub'])->first()
                ?? User::where('email', $google['email'])->first();
            $isNew = ! $user;
            $user ??= new User(['name' => $google['name'] ?: Str::before($google['email'], '@'), 'email' => $google['email']]);

            // Google has verified this address, so linking by email is safe.
            $user->google_id = $google['sub'];
            $user->avatar = $google['picture'] ?? $user->avatar;
            $user->email_verified_at ??= now();
            $user->save();

            return [$user, $isNew];
        });

        return ['user' => $user, 'token' => $this->issueToken($user, $deviceName ?: 'google'), 'is_new_user' => $isNew];
    }

    /**
     * Emails a new code. Unknown (or already verified, for verify_email)
     * addresses get the same answer, so the API does not reveal who has an
     * account.
     *
     * @return int seconds until another code may be requested
     *
     * @throws AuthFlowException when asked again too soon
     */
    public function sendCode(string $email, string $purpose): int
    {
        $user = User::where('email', $email)->first();
        $eligible = $user && ($purpose === EmailOtp::RESET_PASSWORD || ! $user->hasVerifiedEmail());

        if ($eligible) {
            $this->otps->send($user, $purpose);
        }

        return config('auth.otp.resend_after');
    }

    /**
     * Confirms the address with its code and signs the person in.
     *
     * @return array{user: User, token: string}
     */
    public function verifyEmail(string $email, string $code, ?string $deviceName = null): array
    {
        $otp = $this->otps->verify($email, EmailOtp::VERIFY_EMAIL, $code);
        $otp->update(['used_at' => now()]);

        $user = $otp->user;
        if (! $user->hasVerifiedEmail()) {
            $user->markEmailAsVerified();
        }

        return ['user' => $user, 'token' => $this->issueToken($user, $deviceName)];
    }

    /**
     * Checks a password-reset code and returns a short-lived reset token.
     *
     * @return array{reset_token: string, expires_in: int}
     */
    public function verifyResetCode(string $email, string $code): array
    {
        $otp = $this->otps->verify($email, EmailOtp::RESET_PASSWORD, $code);
        $token = Str::random(64);
        $otp->update(['reset_token_hash' => $this->otps->hashToken($token)]);

        return ['reset_token' => $token, 'expires_in' => config('auth.otp.reset_token_ttl') * 60];
    }

    /**
     * Sets a new password and signs out every device.
     *
     * @throws AuthFlowException when the reset token is wrong or too old
     */
    public function resetPassword(string $email, string $resetToken, string $password): void
    {
        DB::transaction(function () use ($email, $resetToken, $password) {
            $otp = EmailOtp::for($email, EmailOtp::RESET_PASSWORD)
                ->whereNotNull('verified_at')->whereNull('used_at')->whereNotNull('reset_token_hash')
                ->lockForUpdate()->first();

            $valid = $otp
                && hash_equals($otp->reset_token_hash, $this->otps->hashToken($resetToken))
                && $otp->verified_at->copy()->addMinutes(config('auth.otp.reset_token_ttl'))->isFuture();

            if (! $valid) {
                throw new AuthFlowException(
                    'This reset session has expired. Please request a new code.',
                    'reset_token_invalid',
                );
            }

            $otp->update(['used_at' => now()]);

            $user = $otp->user;
            $user->password = $password;
            $user->email_verified_at ??= now();
            $user->save();
            $user->tokens()->delete();
        });
    }

    /** Whether new accounts must confirm their email or phone with a code. */
    public function codesRequired(): bool
    {
        return (bool) config('auth.otp.required');
    }

    public function logout(User $user): void
    {
        $user->currentAccessToken()?->delete();
    }

    public function issueToken(User $user, ?string $deviceName = null): string
    {
        return $user->createToken($deviceName ?: 'mobile')->plainTextToken;
    }
}
