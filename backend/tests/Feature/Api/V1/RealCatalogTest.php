<?php

namespace Tests\Feature\Api\V1;

use App\Models\Category;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\User;
use Database\Seeders\CatalogSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** CATALOG_SHOW_SAMPLES=false: customers only see what real farmers upload. */
class RealCatalogTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(CatalogSeeder::class);
        config(['catalog.show_samples' => false]);
    }

    public function test_sample_farms_and_products_are_hidden(): void
    {
        $sample = Product::firstOrFail();

        $this->getJson('/api/v1/products')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/farmers')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/products/{$sample->id}")->assertNotFound();
        $this->getJson("/api/v1/farmers/{$sample->farmer_id}")->assertNotFound();
        $this->getJson('/api/v1/categories')->assertJsonCount(5, 'data');
    }

    public function test_a_farmers_upload_reaches_customers_with_its_photo(): void
    {
        Storage::fake('public');
        $user = User::factory()->create();
        $farm = Farmer::factory()->create(['user_id' => $user->id, 'name' => 'Real Farm']);
        Farmer::factory()->create(['user_id' => User::factory()]); // nothing to sell yet
        Sanctum::actingAs($user);

        $this->post('/api/v1/farmer/products', [
            'status' => 'published',
            'name' => 'Fresh mango',
            'category' => Category::where('slug', 'fruits')->value('slug'),
            'description' => 'Picked today.',
            'province' => 'Kandal',
            'price' => 2, 'unit' => 'kg',
            'stock_quantity' => 30, 'stock_unit' => 'kg',
            'photos' => [UploadedFile::fake()->image('mango.jpg')],
        ], ['Accept' => 'application/json'])->assertCreated();

        $photo = $this->getJson('/api/v1/products')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Fresh mango')
            ->assertJsonPath('data.0.farm', 'Real Farm')
            ->json('data.0.photo');
        $this->assertStringContainsString('/storage/products/', $photo);
        Storage::disk('public')->assertExists(explode('/storage/', $photo)[1]);

        $this->getJson('/api/v1/farmers')->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $farm->id);
    }
}
