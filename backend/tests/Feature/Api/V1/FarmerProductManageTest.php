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

class FarmerProductManageTest extends TestCase
{
    use RefreshDatabase;

    private Farmer $farmer;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('public');
        $user = User::factory()->create();
        $this->farmer = Farmer::factory()->create(['user_id' => $user->id]);
        Sanctum::actingAs($user);
    }

    /** A complete listing with one stored photo. */
    private function listing(array $overrides = []): Product
    {
        $product = Product::factory()->for($this->farmer)->create($overrides + [
            'stock_quantity' => 120,
            'stock_unit' => 'kg',
            'status' => Product::PUBLISHED,
        ]);
        $path = UploadedFile::fake()->image('p.jpg')->store("products/{$product->id}", 'public');
        $product->photos()->create(['path' => $path, 'position' => 0]);

        return $product;
    }

    public function test_a_farmer_lists_only_their_own_products(): void
    {
        $mine = $this->listing(['name' => 'Mango']);
        Product::factory()->for($this->farmer)->create(['name' => 'Rice draft', 'status' => Product::DRAFT]);
        Product::factory()->create(['name' => 'Not mine']);

        $this->getJson('/api/v1/farmer/products')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.name', 'Rice draft')
            ->assertJsonPath('data.1.id', $mine->id)
            ->assertJsonPath('data.1.stock.quantity', 120)
            ->assertJsonCount(1, 'data.1.photos');
    }

    public function test_price_and_stock_can_be_changed(): void
    {
        $product = $this->listing();

        $this->patchJson("/api/v1/farmer/products/{$product->id}", ['price' => 3.2])
            ->assertOk()
            ->assertJsonPath('data.price', 3.2);

        $this->patchJson("/api/v1/farmer/products/{$product->id}", ['stock_quantity' => 0])
            ->assertOk()
            ->assertJsonPath('data.stock.availability', 'out_of_stock')
            ->assertJsonPath('data.is_available', false);

        $this->patchJson("/api/v1/farmer/products/{$product->id}", ['stock_quantity' => 40])
            ->assertOk()
            ->assertJsonPath('data.stock.availability', 'available')
            ->assertJsonPath('data.is_available', true);
    }

    public function test_pausing_hides_the_listing_and_resuming_shows_it(): void
    {
        $product = $this->listing();

        $this->patchJson("/api/v1/farmer/products/{$product->id}", ['status' => 'paused'])
            ->assertOk()
            ->assertJsonPath('data.status', 'paused');
        $this->getJson('/api/v1/products')->assertJsonCount(0, 'data');

        $this->patchJson("/api/v1/farmer/products/{$product->id}", ['status' => 'published'])->assertOk();
        $this->getJson('/api/v1/products')->assertJsonCount(1, 'data');
    }

    public function test_an_incomplete_draft_cannot_be_published(): void
    {
        $draft = Product::factory()->for($this->farmer)->create([
            'status' => Product::DRAFT, 'category_id' => null, 'price' => null, 'unit' => null,
        ]);

        $this->patchJson("/api/v1/farmer/products/{$draft->id}", ['status' => 'published'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['status' => 'Add a category, a price, stock and a photo before publishing.']);
        $this->assertSame(Product::DRAFT, $draft->fresh()->status);
    }

    public function test_a_product_can_be_deleted_with_its_photos(): void
    {
        $product = $this->listing();
        $path = $product->photos()->value('path');

        $this->deleteJson("/api/v1/farmer/products/{$product->id}")->assertNoContent();

        $this->assertModelMissing($product);
        Storage::disk('public')->assertMissing($path);
    }

    public function test_another_farms_product_cannot_be_touched(): void
    {
        $other = Product::factory()->create(['category_id' => Category::factory()]);

        $this->patchJson("/api/v1/farmer/products/{$other->id}", ['price' => 1])->assertNotFound();
        $this->deleteJson("/api/v1/farmer/products/{$other->id}")->assertNotFound();
        $this->assertModelExists($other);
    }

    public function test_bad_values_are_refused(): void
    {
        $product = $this->listing();

        $this->patchJson("/api/v1/farmer/products/{$product->id}", ['price' => 0, 'stock_quantity' => -1, 'status' => 'scheduled'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['price', 'stock_quantity', 'status']);
    }
}
