<?php

namespace Tests\Feature\Api\V1;

use App\Models\Category;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class FarmerProductTest extends TestCase
{
    use RefreshDatabase;

    private Farmer $farmer;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('public');
        Category::factory()->create(['slug' => 'fruits', 'emoji' => '🥭']);
        $user = User::factory()->create();
        $this->farmer = Farmer::factory()->create(['user_id' => $user->id]);
        Sanctum::actingAs($user);
    }

    private function listing(array $overrides = []): array
    {
        return $overrides + [
            'status' => 'published',
            'name' => 'Fresh Mango',
            'category' => 'fruits',
            'description' => 'Sweet, ripe mangoes picked by hand.',
            'variety' => 'Keo Romeat Mango',
            'province' => 'Kampong Speu',
            'district' => 'Phnom Sruoch',
            'photos' => [
                UploadedFile::fake()->image('main.jpg', 800, 800),
                UploadedFile::fake()->image('side.png', 800, 800),
            ],
            'price' => '2.50',
            'unit' => 'kg',
            'min_order' => '5',
            'wholesale_price' => '2.20',
            'bulk_discount' => '5',
            'stock_quantity' => '120',
            'stock_unit' => 'kg',
            'low_stock_alert' => '10',
            'harvested_on' => '2026-12-18',
            'next_harvest_on' => '2027-01-15',
            'availability' => 'available',
            'is_organic' => '0',
            'production_method' => 'traditional',
            'quality_grade' => 'A',
            'farm_pickup' => '1',
            'delivery' => '1',
            'delivery_areas' => ['Phnom Penh', 'Kampong Speu'],
            'delivery_fee' => '1.00',
            'delivery_time' => '1–2 days',
            'pickup_location' => 'Sokha Farm, Phnom Sruoch',
            'contact_phone' => '+855 12 345 678',
        ];
    }

    public function test_a_farmer_publishes_a_product_with_photos(): void
    {
        $response = $this->post('/api/v1/farmer/products', $this->listing(), ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.status', 'published')
            ->assertJsonPath('data.name', 'Fresh Mango')
            ->assertJsonPath('data.category', 'fruits')
            ->assertJsonPath('data.emoji', '🥭')
            ->assertJsonPath('data.price', 2.5)
            ->assertJsonPath('data.stock.quantity', 120)
            ->assertJsonPath('data.quality.is_organic', false)
            ->assertJsonPath('data.quality.chemical_free', null)
            ->assertJsonPath('data.delivery.areas', ['Phnom Penh', 'Kampong Speu'])
            ->assertJsonPath('data.delivery.contact_phone', '+85512345678')
            ->assertJsonCount(2, 'data.photos');

        $product = Product::query()->findOrFail($response->json('data.id'));
        $this->assertSame($this->farmer->id, $product->farmer_id);
        $this->assertSame(0, $product->photos[0]->position);
        Storage::disk('public')->assertExists($product->photos->pluck('path')->all());

        // Customers see it in the catalogue, with its main photo.
        $this->getJson('/api/v1/products')
            ->assertOk()
            ->assertJsonPath('data.0.name', 'Fresh Mango')
            ->assertJsonPath('data.0.photo', $product->photos[0]->url());
    }

    public function test_a_draft_needs_only_a_name_and_stays_hidden(): void
    {
        $response = $this->post('/api/v1/farmer/products', ['status' => 'draft', 'name' => 'Mango'], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.status', 'draft')
            ->assertJsonPath('data.price', null);

        $this->getJson('/api/v1/products')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/products/'.$response->json('data.id'))->assertNotFound();
    }

    public function test_a_scheduled_listing_appears_when_due(): void
    {
        $this->post('/api/v1/farmer/products', $this->listing(['status' => 'scheduled', 'publish_at' => now()->addDay()->toIso8601String()]), ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.status', 'scheduled');

        $this->getJson('/api/v1/products')->assertJsonCount(0, 'data');
        $this->travel(2)->days();
        $this->getJson('/api/v1/products')->assertJsonCount(1, 'data');
    }

    public function test_a_published_listing_needs_the_required_fields_and_a_photo(): void
    {
        $this->post('/api/v1/farmer/products', ['status' => 'published', 'name' => 'Mango'], ['Accept' => 'application/json'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors([
                'photos' => 'Add at least 1 photo of your product.',
                'category', 'price', 'unit', 'stock_quantity', 'stock_unit',
            ]);
        $this->assertSame(0, Product::query()->count());
    }

    public function test_bad_values_are_refused(): void
    {
        $this->post('/api/v1/farmer/products', $this->listing([
            'unit' => 'litre',
            'next_harvest_on' => '2026-12-01',
            'photos' => [UploadedFile::fake()->create('notes.pdf', 10, 'application/pdf')],
            'status' => 'scheduled',
        ]), ['Accept' => 'application/json'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['unit', 'next_harvest_on', 'photos.0', 'publish_at']);
    }

    public function test_at_most_six_photos(): void
    {
        $photos = array_map(fn ($i) => UploadedFile::fake()->image("p$i.jpg"), range(1, 7));

        $this->post('/api/v1/farmer/products', $this->listing(['photos' => $photos]), ['Accept' => 'application/json'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['photos' => 'You can add up to 6 photos.']);
    }

    public function test_the_dashboard_counts_stock_and_only_published_listings_as_active(): void
    {
        $this->post('/api/v1/farmer/products', $this->listing(), ['Accept' => 'application/json'])->assertCreated();
        $this->post('/api/v1/farmer/products', ['status' => 'draft', 'name' => 'Rice', 'stock_quantity' => '30', 'stock_unit' => 'kg'], ['Accept' => 'application/json'])->assertCreated();

        $this->getJson('/api/v1/farmer/dashboard')
            ->assertOk()
            ->assertJsonPath('data.products.total', 2)
            ->assertJsonPath('data.products.active', 1)
            ->assertJsonPath('data.stock.amount', 150)
            ->assertJsonPath('data.stock.unit', 'kg');
    }

    public function test_customers_and_guests_cannot_upload(): void
    {
        Sanctum::actingAs(User::factory()->create());
        $this->post('/api/v1/farmer/products', $this->listing(), ['Accept' => 'application/json'])->assertForbidden();

        $this->app['auth']->forgetGuards();
        $this->post('/api/v1/farmer/products', $this->listing(), ['Accept' => 'application/json'])->assertUnauthorized();
    }
}
