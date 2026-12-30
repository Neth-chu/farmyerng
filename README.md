# FarmYerng

Fresh produce from local farms.

```
frontend/   Flutter app (Android, iOS, web)
backend/    Laravel 13 REST API (PostgreSQL, Sanctum auth)
```

## Frontend

```bash
cd frontend
flutter pub get
flutter run            # pick a connected device or emulator
flutter run -d chrome  # run on the web
flutter analyze && flutter test
```

Code layout (`frontend/lib/`):

```
main.dart                     app entry, theme and bottom tab navigation
screens/home_screen.dart      home: search, categories, products, farmers
screens/explore_screen.dart
widgets/animated_splash.dart  launch animation
widgets/collapsible.dart
data/home_data.dart           sample data (replace with backend API later)
theme/brand.dart              brand colors and spacing
```

## Backend

```bash
cd backend
composer install
cp .env.example .env        # set the database settings
php artisan key:generate
php artisan migrate --seed
php artisan serve           # http://localhost:8000/api/v1
```

See [backend/README.md](backend/README.md) for the structure and endpoints.

## Authentication

Email + password with 6-digit email codes, Google, Telegram, and password reset.
Setup (Gmail SMTP, Google OAuth clients), API reference and tests:
[docs/authentication.md](docs/authentication.md).
