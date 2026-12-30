<?php

namespace Tests\Feature\Api\V1;

use App\Models\Farmer;
use App\Models\Product;
use Database\Seeders\CatalogSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class CatalogTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(CatalogSeeder::class);
    }

    public function test_lists_categories_in_order(): void
    {
        $this->getJson('/api/v1/categories')
            ->assertOk()
            ->assertJsonCount(5, 'data')
            ->assertJsonPath('data.0', ['id' => 'vegetables', 'label' => 'Vegetables', 'emoji' => '🥬']);
    }

    public function test_lists_products_with_farm_and_category(): void
    {
        $this->getJson('/api/v1/products')
            ->assertOk()
            ->assertJsonCount(6, 'data')
            ->assertJsonStructure(['data' => [['id', 'name', 'emoji', 'tint', 'price', 'unit', 'category', 'farm']], 'meta', 'links']);
    }

    public function test_products_show_their_delivery_fee(): void
    {
        $farmer = Farmer::factory()->create();
        $delivered = Product::factory()->for($farmer)->create(['delivery' => true, 'delivery_fee' => 1.5]);
        $pickup = Product::factory()->for($farmer)->create(['delivery' => false, 'delivery_fee' => 2]);

        $this->getJson("/api/v1/products/{$delivered->id}")->assertOk()->assertJsonPath('data.delivery_fee', 1.5);
        $this->getJson("/api/v1/products/{$pickup->id}")->assertOk()->assertJsonPath('data.delivery_fee', null);
    }

    public function test_one_product_shows_everything_the_farmer_shared(): void
    {
        $farmer = Farmer::factory()->create(['name' => 'Sokha Farm', 'province' => 'Kampong Speu']);
        $product = Product::factory()->for($farmer)->create([
            'name' => 'Sweet mango',
            'description' => 'Picked this morning.',
            'variety' => 'Keo Romeat',
            'province' => 'Kampong Speu',
            'district' => 'Oudong',
            'harvested_on' => '2026-12-26',
            'stock_quantity' => 120,
            'stock_unit' => 'kg',
            'quality_grade' => 'A',
            'production_method' => 'traditional',
            'delivery' => true,
            'delivery_fee' => 1,
            'delivery_areas' => ['Phnom Penh'],
            'delivery_time' => 'Same day',
            'contact_phone' => '+85512345678',
        ]);
        Storage::fake('public');
        $product->photos()->create(['path' => 'products/1/a.jpg', 'position' => 0]);
        $product->photos()->create(['path' => 'products/1/b.jpg', 'position' => 1]);

        $this->getJson("/api/v1/products/{$product->id}")
            ->assertOk()
            ->assertJsonPath('data.description', 'Picked this morning.')
            ->assertJsonPath('data.variety', 'Keo Romeat')
            ->assertJsonPath('data.origin', 'Oudong, Kampong Speu')
            ->assertJsonPath('data.harvested_on', '2026-12-26')
            ->assertJsonPath('data.stock', ['quantity' => 120, 'unit' => 'kg'])
            ->assertJsonPath('data.quality_grade', 'A')
            ->assertJsonPath('data.production_method', 'traditional')
            ->assertJsonPath('data.delivery', true)
            ->assertJsonPath('data.delivery_areas', ['Phnom Penh'])
            ->assertJsonPath('data.delivery_time', 'Same day')
            ->assertJsonPath('data.farm', 'Sokha Farm')
            ->assertJsonPath('data.farm_province', 'Kampong Speu')
            ->assertJsonCount(2, 'data.photos')
            ->assertJsonMissingPath('data.contact_phone');
    }

    public function test_filters_products_by_category(): void
    {
        $this->getJson('/api/v1/products?category=vegetables')
            ->assertOk()
            ->assertJsonCount(2, 'data');

        $this->getJson('/api/v1/products?category=all')->assertJsonCount(6, 'data');
    }

    public function test_searches_products_by_name_or_farm(): void
    {
        $this->getJson('/api/v1/products?search=MANGO')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Sweet mango');

        $this->getJson('/api/v1/products?search=sokha')->assertJsonCount(2, 'data');
    }

    public function test_hides_unavailable_products(): void
    {
        Product::where('name', 'Bok choy')->update(['is_available' => false]);

        $this->getJson('/api/v1/products')->assertJsonCount(5, 'data');
    }

    public function test_shows_a_farmer_with_products(): void
    {
        $farmer = Farmer::where('name', 'Sokha Farm')->firstOrFail();

        $this->getJson("/api/v1/farmers/{$farmer->id}")
            ->assertOk()
            ->assertJsonPath('data.name', 'Sokha Farm')
            ->assertJsonCount(2, 'data.products');
    }

    public function test_unknown_product_returns_json_404(): void
    {
        $this->getJson('/api/v1/products/9999')->assertNotFound()->assertJsonStructure(['message']);
    }
}
