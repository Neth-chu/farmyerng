This repo has two parts: a Flutter mobile app in `frontend/` (Android, iOS, web) and a Laravel 13 REST API in `backend/` (PostgreSQL, Sanctum token auth). Prioritize mobile-first patterns, performance, and cross-platform compatibility.

## Commands

Run Flutter commands from `frontend/`:

```bash
flutter pub add <package>  # add a dependency (resolves compatible versions)
flutter pub get            # install dependencies
flutter run                # run on a device/emulator (-d chrome for web)
flutter analyze            # lint + static analysis
flutter test               # widget/unit tests
dart format lib test       # format
```

Run `flutter analyze` and `flutter test` before declaring any frontend task done. For backend changes, run `php artisan test` and `vendor/bin/pint` in `backend/`.

## Structure

Paths below are relative to `frontend/`.

- `lib/main.dart` — app entry, theme, bottom tab navigation.
- `lib/screens/` — one file per screen.
- `lib/widgets/` — shared widgets.
- `lib/theme/brand.dart` — brand colors and spacing; use these instead of hard-coded colors.
- `lib/data/` — models and sample data (to be replaced by backend API calls).
- Assets go in `assets/` and must be listed under `flutter: assets:` in `pubspec.yaml`.

## Rules

- `android/`, `ios/` and `web/` are checked in; edit them only for native config (app name, permissions, icons).
- Check the Flutter docs for the installed SDK version (`flutter --version`) rather than relying on memory — APIs get deprecated between releases.

## Backend (Laravel)

- Endpoints live in `routes/api.php` under `/api/v1`; controllers in `app/Http/Controllers/Api/V1/` stay thin.
- Validate input with FormRequests (`app/Http/Requests/Api/V1/`) and shape output with API Resources (`app/Http/Resources/V1/`).
- Put reusable query logic in model scopes and business logic in `app/Services/`.
- Every new endpoint gets a feature test in `tests/Feature/Api/V1/`.
- Use `composer require` for packages and `php artisan make:*` for new classes.
