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

class FarmerProductEditTest extends TestCase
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

    /** A complete listing with [photos] stored photos. */
    private function listing(array $overrides = [], int $photos = 1): Product
    {
        $product = Product::factory()->for($this->farmer)->create($overrides + [
            'price' => 2.5,
            'unit' => 'kg',
            'stock_quantity' => 120,
            'stock_unit' => 'kg',
            'variety' => 'Keo Romeat',
            'status' => Product::PUBLISHED,
        ]);
        for ($i = 0; $i < $photos; $i++) {
            $path = UploadedFile::fake()->image("p$i.jpg")->store("products/{$product->id}", 'public');
            $product->photos()->create(['path' => $path, 'position' => $i]);
        }

        return $product;
    }

    public function test_the_edit_form_changes_only_the_fields_sent(): void
    {
        $product = $this->listing(['description' => 'Old']);
        $vegetables = Category::factory()->create(['slug' => 'vegetables', 'emoji' => '🥬']);

        $this->post("/api/v1/farmer/products/{$product->id}", [
            'name' => 'Keo Romeat Mango',
            'category' => 'vegetables',
            'description' => 'Sweet, ripe mangoes.',
            'price' => '3.25',
            'unit' => 'kg',
            'stock_quantity' => '80',
            'harvested_on' => '2026-12-18',
            'is_organic' => '1',
            'quality_grade' => 'A',
            'delivery' => '1',
            'delivery_fee' => '1',
            'delivery_time' => '1–2 days',
        ], ['Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonPath('data.name', 'Keo Romeat Mango')
            ->assertJsonPath('data.category', 'vegetables')
            ->assertJsonPath('data.emoji', '🥬')
            ->assertJsonPath('data.price', 3.25)
            ->assertJsonPath('data.stock.quantity', 80)
            ->assertJsonPath('data.quality.is_organic', true)
            ->assertJsonPath('data.delivery.time', '1–2 days')
            ->assertJsonPath('data.status', Product::PUBLISHED);

        $product->refresh();
        $this->assertSame($vegetables->id, $product->category_id);
        $this->assertSame('Keo Romeat', $product->variety, 'Fields not sent are kept.');
        $this->assertSame('2026-12-18', $product->harvested_on->toDateString());
    }

    public function test_photos_can_be_removed_and_added(): void
    {
        $product = $this->listing(photos: 3);
        [$first, $second, $third] = $product->photos()->get()->all();

        $this->post("/api/v1/farmer/products/{$product->id}", [
            'remove_photos' => [$first->id],
            'photos' => [UploadedFile::fake()->image('new.jpg')],
        ], ['Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonCount(3, 'data.photos')
            ->assertJsonPath('data.photos.0.id', $second->id)
            ->assertJsonPath('data.photos.0.position', 0)
            ->assertJsonPath('data.photos.1.id', $third->id)
            ->assertJsonPath('data.photos.2.position', 2);

        Storage::disk('public')->assertMissing($first->path);
        Storage::disk('public')->assertExists($product->photos()->get()->last()->path);
    }

    public function test_a_listing_for_sale_keeps_its_required_fields_and_a_photo(): void
    {
        $product = $this->listing();
        $photo = $product->photos()->first();

        $this->post("/api/v1/farmer/products/{$product->id}", [
            'name' => '',
            'price' => '',
            'remove_photos' => [$photo->id],
        ], ['Accept' => 'application/json'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['name', 'price']);

        $this->post("/api/v1/farmer/products/{$product->id}", [
            'remove_photos' => [$photo->id],
        ], ['Accept' => 'application/json'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['photos' => 'Add at least 1 photo of your product.']);

        Storage::disk('public')->assertExists($photo->path);
        $this->assertSame(2.5, (float) $product->refresh()->price);
    }

    public function test_a_draft_can_be_saved_incomplete(): void
    {
        $product = $this->listing(['status' => Product::DRAFT], photos: 0);

        $this->post("/api/v1/farmer/products/{$product->id}", [
            'name' => 'Green Mango',
            'price' => '',
        ], ['Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonPath('data.name', 'Green Mango')
            ->assertJsonPath('data.price', null)
            ->assertJsonPath('data.status', Product::DRAFT);
    }

    public function test_stock_at_zero_marks_the_product_out_of_stock(): void
    {
        $product = $this->listing();

        $this->post("/api/v1/farmer/products/{$product->id}", ['stock_quantity' => '0'], ['Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonPath('data.stock.availability', 'out_of_stock')
            ->assertJsonPath('data.is_available', false);
    }

    public function test_no_more_than_six_photos(): void
    {
        $product = $this->listing(photos: 5);

        $this->post("/api/v1/farmer/products/{$product->id}", [
            'photos' => [UploadedFile::fake()->image('a.jpg'), UploadedFile::fake()->image('b.jpg')],
        ], ['Accept' => 'application/json'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['photos' => 'You can add up to 6 photos.']);
    }

    public function test_another_farms_product_cannot_be_edited(): void
    {
        $other = Product::factory()->create(['name' => 'Not mine']);

        $this->post("/api/v1/farmer/products/{$other->id}", ['name' => 'Mine now'], ['Accept' => 'application/json'])
            ->assertNotFound();
        $this->assertSame('Not mine', $other->refresh()->name);
    }

    public function test_customers_cannot_edit_products(): void
    {
        $product = $this->listing();
        Sanctum::actingAs(User::factory()->create());

        $this->post("/api/v1/farmer/products/{$product->id}", ['name' => 'Hacked'], ['Accept' => 'application/json'])
            ->assertForbidden();
    }
}
