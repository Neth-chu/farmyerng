# FarmYerng API (Laravel)

REST API for the FarmYerng Flutter app. Laravel 13, Sanctum token auth, Supabase PostgreSQL (SQLite works for local dev).

## Browser admin dashboard

Open **http://127.0.0.1:8000/** while `php artisan serve` is running.
The dashboard is served directly by Laravel; no Flutter web build or Node build
is needed. Its CSS, JavaScript, and fonts are bundled in `public/admin/`.

The public landing view shows the dashboard layout and sign-in form. Live
marketplace data requires a verified admin account. To grant access to an
existing account with a verified email and password:

```bash
php artisan admin:catalog-access your-admin@example.com
```

The web dashboard uses Laravel session cookies and CSRF-protected forms.
Overview shows paid, non-cancelled revenue, order counts, registered farmers,
live products, recent orders, and category totals. Week and Month switch between
seven daily and six monthly revenue buckets in Cambodia time. Revenue is grouped
by order creation date; the schema does not store a payment collection date.

Orders supports search, status filters, and pagination. Products supports editing
names, prices, categories, and availability. Categories supports creation, renaming,
emoji, and display order. Farmers lists the registered farms. Catalog changes use
the same records as the customer and farmer apps. Orders and farmers are read-only.

Use `php artisan admin:catalog-access your-admin@example.com --revoke` to remove
access. The dashboard does not create or promote an account automatically.

Checks: `php artisan test --filter=AdminWebTest`. Optional browser layout smoke
checks are in `tests/Browser/admin_smoke.mjs`; run with Node 22+ against a temporary
headless Chrome instance on debugging port 9227 and the app on port 8000. The
script checks 1440px, 390px, and 320px layouts and closes that browser afterward.

## Setup

```bash
composer install
cp .env.example .env        # fill in DB_USERNAME / DB_PASSWORD from Supabase
php artisan key:generate
php artisan tinker --execute="DB::statement('create schema if not exists app')"  # first time only
php artisan migrate --seed  # creates tables + sample catalogue
php artisan serve           # http://localhost:8000
```

## Database (Supabase)

- Connect through the **session pooler** (`aws-0-eu-west-1.pooler.supabase.com:5432`, user `postgres.<project-ref>`). The direct `db.<ref>.supabase.co` host is IPv6-only.
- Laravel's tables live in the `app` schema (`DB_SCHEMA=app`), not `public`. Supabase's Data API exposes `public` to anyone with the anon key, so keep tables out of it.
- Tests always use in-memory SQLite (see `phpunit.xml`) and never touch Supabase.

## Structure

```
app/
  Http/
    Controllers/Api/V1/   thin controllers, one per resource
    Requests/Api/V1/      validation (FormRequest)
    Resources/V1/         JSON shape returned to the app
  Models/                 Eloquent models + query scopes
  Services/               business logic used by controllers (e.g. AuthService)
database/
  migrations/  factories/  seeders/   (CatalogSeeder = sample data)
routes/api.php            all endpoints, versioned under /api/v1
tests/Feature/Api/V1/     endpoint tests
```

Product photos: with `PRODUCT_PHOTO_DISK=supabase` they go to the public
Supabase Storage bucket `product-photos` (fill in the `SUPABASE_*` values).
With `public` they stay on this machine and need `php artisan storage:link`.

Customers only see products from signed-up farmers;
`CATALOG_SHOW_SAMPLES=true` adds the seeded sample farms.

Adding a feature: migration → model → FormRequest → Resource → controller → route → feature test.

## Endpoints (`/api/v1`)

| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/auth/register` | – | name, email, password, password_confirmation → `{user, token}` |
| POST | `/auth/login` | – | email, password → `{user, token}` |
| GET | `/auth/me` | Bearer | current user |
| POST | `/auth/logout` | Bearer | revokes the token |
| GET | `/categories` | – | |
| GET | `/products` | – | `?category=fruits&search=mango&per_page=20`; `sort=popular` lists only ordered products, most ordered first |
| GET | `/products/{id}` | – | includes `rating`, `review_count` and the latest 20 `reviews` |
| GET | `/products/{id}/reviews` | – | newest first, 20 per page |
| POST | `/products/{id}/reviews` | Bearer | `rating` 1–5, optional `comment`; only after delivery, a second one replaces the first |
| GET | `/farmers` | – | sorted by rating |
| GET | `/farmers/{id}` | – | includes the farmer's products |

| GET | `/payway/methods` | – | online ways to pay; empty when PayWay is off |
| POST | `/payway/payments` | Bearer | same body as an order plus `idempotency_key`; reserves stock and starts the payment |
| GET | `/payway/payments/{id}` | Bearer | checks with PayWay; returns the order once paid |

`GET /up` is the health check.

## ABA PayWay

Set the `PAYWAY_*` values in `.env` (see `.env.example`), then run `php artisan migrate`.

- The app polls the payment, so checkout works without the callback. For the
  callback to arrive, `PAYWAY_CALLBACK_URL` must be a public HTTPS address
  ending in `/api/payway/callback`; `localhost` is not reachable from ABA.
- Keep `php artisan schedule:work` running (cron with `schedule:run` in
  production). It confirms payments made after the app was closed and puts
  stock from unpaid orders back on sale.

## Checks

```bash
php artisan test
vendor/bin/pint     # code style
```
