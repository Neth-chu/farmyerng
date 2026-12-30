# farmyerng

A Flutter marketplace for local farms.

## Admin dashboard design preview

Run from `frontend/`:

```sh
flutter run -d chrome -t lib/main_admin.dart
```

The separate entry point includes Overview, Orders, Farmers, and Catalog screens.
The first three use sample data for the dashboard design. Catalog connects to
the Laravel API and requires an admin account. It supports editing existing
farmer product names, prices, categories, and availability, plus creating and
renaming categories.

Catalog changes update the same database read by the customer home screen and
farmer app. Customer home shows uploaded product photos and reloads when the
Home tab becomes active, when the app resumes, or on pull-to-refresh. Only
published (or due scheduled), available products appear in the customer feed.
The feed currently loads the newest 100 products.

From `backend/`, prepare the database and grant access to an existing account
with a verified email and password:

```sh
php artisan migrate
php artisan storage:link
php artisan admin:catalog-access admin@example.com
```

Use the intended account email instead of the example. Admin access cannot be
selected during registration. To remove access:

```sh
php artisan admin:catalog-access admin@example.com --revoke
```

Start the backend with `php artisan serve`. Both Flutter entry points use
`API_BASE_URL`; for a deployed server or a physical device, provide its reachable
URL to both apps:

```sh
flutter run -t lib/main.dart --dart-define=API_BASE_URL=https://your-api.example.com
flutter run -d chrome -t lib/main_admin.dart --dart-define=API_BASE_URL=https://your-api.example.com
```

Sign in under **Admin → Catalog**. The admin token is kept in memory separately
from the customer session. Sign out to revoke it. The sales and orders dashboard
remains a design preview; its sample figures are not sent to the customer app.
