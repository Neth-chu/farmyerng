# Authentication

How FarmYerng signs people in, how to configure it, and how to test it.

Customers can:

- register with name, email and password, then confirm the email with a 6-digit code;
- sign in with email and password ("Remember Me" keeps them signed in);
- sign in with Google;
- sign in with Telegram;
- reset a forgotten password with a 6-digit code sent by email.

Every successful sign-in returns a Laravel Sanctum token. The app stores it in the Android Keystore / iOS Keychain (`flutter_secure_storage`) when "Remember Me" is on, and for Google, Telegram and new sign-ups. On launch, the splash screen checks the saved token with `GET /auth/me`.

## Flows

| Flow | App screens | API calls |
|---|---|---|
| Register | Welcome → Sign Up → Verify Your Email → Home | `register` → `verify-otp` |
| Sign in | Welcome → Sign In → Home | `login` |
| Unverified sign-in | Sign In → Verify Your Email → Home | `login` (403, a new code is sent) → `verify-otp` |
| Google | Welcome / Sign In / Sign Up → Google account picker → Home | `google` |
| Forgot password | Sign In → Forgot Password → Enter Verification Code → Create New Password → Success → Sign In | `forgot-password` → `verify-reset-otp` → `reset-password` |
| Log out | Account tab → Log Out | `logout` |

## Email codes

- 6 digits, from `random_int` (cryptographically secure).
- Stored only as an HMAC-SHA256 hash keyed with `APP_KEY`, in `email_otps`.
- Valid for 5 minutes (`AUTH_OTP_TTL`).
- One new code per address every 60 seconds (`AUTH_OTP_RESEND_AFTER`). Sending a new code cancels the old one.
- After 5 wrong guesses (`AUTH_OTP_MAX_ATTEMPTS`) the code is locked; the person must request a new one.
- A correct password-reset code returns a one-time reset token, valid for 10 minutes (`AUTH_RESET_TOKEN_TTL`). Resetting the password signs out every device.
- `send-otp`, `resend-otp` and `forgot-password` give the same answer whether or not the email has an account, so the API doesn't reveal who is registered.

## API

Base URL: `{APP_URL}/api/v1/auth`. Send `Accept: application/json` and JSON bodies. Every error has a `message`; expected problems also have an `error` code, and validation errors have `errors` per field.

| Method and path | Body | Success | Typical errors |
|---|---|---|---|
| `POST register` | `name`, `email`, `password`, `password_confirmation` | `201` `{message, email, verification_required, resend_in, expires_in}`; a code is emailed | `422` invalid email, email taken, weak password, passwords differ |
| `POST login` | `email`, `password`, `device_name?` | `200` `{user, token}` | `422` wrong credentials; `403` `email_not_verified` (a code is emailed; includes `email`, `resend_in`) |
| `POST google` | `id_token`, `device_name?` | `200` `{user, token, is_new_user}` | `401` `google_token_invalid`; `403` `google_email_unverified`; `503` `google_not_configured` / `google_unreachable` |
| `POST send-otp`, `POST resend-otp` | `email`, `purpose?` (`verify_email` default, or `reset_password`) | `200` `{message, resend_in, expires_in}` | `429` `otp_resend_too_soon` with `retry_after` |
| `POST verify-otp` | `email`, `otp` (6 digits), `device_name?` | `200` `{message, user, token}`; email marked verified | `422` `otp_incorrect` with `attempts_left` / `otp_invalid`; `410` `otp_expired`; `429` `otp_locked` |
| `POST forgot-password` | `email` | `200` `{message, resend_in, expires_in}` | `429` `otp_resend_too_soon` |
| `POST verify-reset-otp` | `email`, `otp` | `200` `{message, reset_token, expires_in}` | same as `verify-otp` |
| `POST reset-password` | `email`, `reset_token`, `password`, `password_confirmation` | `200` `{message}` | `422` `reset_token_invalid`, weak password |
| `GET me` | (Bearer token) | `200` `{data: user}` | `401` |
| `POST logout` | (Bearer token) | `204` | `401` |

A `user` is `{id, name, email, email_verified, avatar, has_password, google_linked, telegram_username, created_at}`.

Telegram sign-in uses `POST telegram` and `POST telegram/poll`. See `TelegramAuthService`.

Rate limits, per IP and per email address, for each endpoint: 6 a minute for `register`, `login`, `send-otp`, `resend-otp` and `forgot-password`; 10 a minute for `google` and the verify and reset endpoints.

## Configuration

### Backend (`backend/.env`)

| Setting | Purpose |
|---|---|
| `GOOGLE_CLIENT_IDS` | The Google OAuth **Web** client id (comma separate several). Tokens for any other audience are refused. |
| `MAIL_*` | How codes are emailed. `MAIL_MAILER=log` writes them to `storage/logs/laravel.log` instead, for local development. |
| `AUTH_OTP_TTL`, `AUTH_OTP_RESEND_AFTER`, `AUTH_OTP_MAX_ATTEMPTS`, `AUTH_RESET_TOKEN_TTL` | Code rules; the defaults are 5 minutes, 60 seconds, 5 tries and 10 minutes. |
| `CACHE_STORE` | Rate limits live in the cache. `file` is fine on one server; use `database` or Redis when you run several. |

Never commit `.env`.

### Gmail (SMTP)

1. Turn on 2-Step Verification for the Gmail account that sends the codes.
2. Create an App Password at https://myaccount.google.com/apppasswords.
3. In `backend/.env`:

   ```env
   MAIL_MAILER=smtp
   MAIL_HOST=smtp.gmail.com
   MAIL_PORT=587
   MAIL_USERNAME=your.address@gmail.com
   MAIL_PASSWORD=the16charapppassword
   MAIL_FROM_ADDRESS=your.address@gmail.com
   ```

Gmail allows about 500 emails a day. For production, use a transactional service such as Resend, Brevo, Mailgun or SendGrid with the same `MAIL_*` settings.

### Google sign-in

The project uses `google_sign_in` (Credential Manager on Android). Firebase is not needed.

In Google Cloud Console, project **FarmYerng** (`farmyerng`):

1. **Google Auth Platform → Get started**: app name FarmYerng, support email, audience External, contact email. While the app is in Testing, add the Google accounts that may sign in under **Audience → Test users**. Before release, publish the app.
2. **Clients → Create client → Web application**, name "FarmYerng backend". Copy the client id (`…apps.googleusercontent.com`). No secret is needed.
3. **Clients → Create client → Android**, package name `com.farmyerng.farmyerng`, SHA-1 of the signing key. The debug and current release builds use the debug key:

   ```
   keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android
   ```

   When you add a real release keystore (and Play App Signing), add another Android client with that SHA-1.
4. Put the Web client id in `backend/.env` as `GOOGLE_CLIENT_IDS`. The app already defaults to it (`lib/config/api_config.dart`); override with `--dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>` if you use another project.

**Current setup (Google Cloud project `farmyerng`, Testing mode):**

- Web client "FarmYerng backend": `246647604217-qpcohmu1u7mal7cf94guh9dakhpm87o5.apps.googleusercontent.com` (public id, not a secret)
- Android client "FarmYerng Android": package `com.farmyerng.farmyerng`, debug-key SHA-1 `FE:79:4B:45:97:1C:C0:48:85:DA:44:1E:A3:99:C3:48:1C:76:55:7C`
- Test users: 2 accounts. Add more under Audience → Test users, or publish the app.

The app passes the Web client id as `serverClientId`, so Google issues the ID token to it. The backend checks the token's signature against Google's public keys, plus its issuer, audience and expiry, and that the email is verified.

### App (`--dart-define`)

| Define | Default |
|---|---|
| `API_BASE_URL` | `http://10.0.2.2:8000` on the Android emulator, otherwise `http://127.0.0.1:8000` |
| `GOOGLE_SERVER_CLIENT_ID` | the FarmYerng Web client id above |

Release builds only allow HTTPS, so build them against a deployed backend:

```
flutter build apk --release \
  --dart-define=API_BASE_URL=https://api.your-domain \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>
```

## Database

- `users`: adds `google_id` (unique, nullable) and `avatar`. `email` and `password` are nullable for Telegram- and Google-only accounts. The migration marks existing email accounts as verified, so nobody is locked out.
- `email_otps`: `user_id` (foreign key, cascade), `email`, `otp_hash`, `purpose`, `expires_at`, `attempts`, `verified_at`, `reset_token_hash`, `used_at`, `created_at`; indexed on `(email, purpose, created_at)`.

Apply with `php artisan migrate`. Never run `migrate:fresh` against the shared Supabase database: it deletes everything. Use a local database for that.

## Testing

```bash
# Backend: 54 feature tests (OTP, reset, Google tokens signed with a test key, rate limits)
cd backend && php artisan test && vendor/bin/pint --test

# App: widget tests against an in-memory copy of the API, on small and large phones
cd frontend && flutter analyze && flutter test

# App on a device against the real backend (php artisan serve must be running).
# QA_EMAIL is a verified test account with QA_PASSWORD.
cd frontend && flutter drive --profile \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/auth_e2e_test.dart -d emulator-5554 \
  --dart-define=QA_EMAIL=... --dart-define=QA_PASSWORD=...
```

The device tests type through the field controllers, because profile builds don't connect the test keyboard. Profile builds allow plain `http://` to the local server; release builds don't.

## Deployment

1. Deploy `backend/` (Railway config is in `backend/railway.json`) with HTTPS, set the production `.env` (`APP_KEY`, `DB_*`, `MAIL_*`, `GOOGLE_CLIENT_IDS`, `CACHE_STORE`) and run `php artisan migrate --force`.
2. Build the app with `API_BASE_URL` pointing at it (see above).
3. For the Play Store: create a release keystore, configure signing in `android/app/build.gradle.kts`, and add its SHA-1 as another Android OAuth client.
4. Keep the database close to the API server. Each request does several queries, and a database on another continent adds seconds to every sign-in.
