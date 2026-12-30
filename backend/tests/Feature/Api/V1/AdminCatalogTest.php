<?php

namespace Tests\Feature\Api\V1;

use App\Models\Category;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AdminCatalogTest extends TestCase
{
    use RefreshDatabase;

    private function admin(): User
    {
        $user = User::factory()->create();
        $user->forceFill(['is_admin' => true])->save();
        Sanctum::actingAs($user);

        return $user;
    }

    public function test_catalog_endpoints_require_admin_access(): void
    {
        $product = Product::factory()->create();
        $category = $product->category;
        $endpoints = [
            ['GET', '/api/v1/admin/products'],
            ['PATCH', "/api/v1/admin/products/{$product->id}"],
            ['POST', '/api/v1/admin/categories'],
            ['PATCH', "/api/v1/admin/categories/{$category->slug}"],
        ];
        foreach ($endpoints as [$method, $url]) {
            $this->json($method, $url)->assertUnauthorized();
        }
        $farmerUser = User::factory()->create();
        Farmer::factory()->create(['user_id' => $farmerUser->id]);
        foreach ([User::factory()->create(), $farmerUser] as $user) {
            Sanctum::actingAs($user);
            foreach ($endpoints as [$method, $url]) {
                $this->json($method, $url)->assertForbidden();
            }
        }
    }

    public function test_admin_sees_drafts_without_exposing_them_to_customers(): void
    {
        $this->admin();
        $farm = Farmer::factory()->create();
        Product::factory()->for($farm)->create(['status' => Product::PUBLISHED, 'name' => 'Visible']);
        Product::factory()->for($farm)->create(['status' => Product::DRAFT, 'category_id' => null]);
        Product::factory()->for($farm)->create(['status' => Product::PAUSED]);
        Product::factory()->for($farm)->create(['status' => Product::SCHEDULED, 'publish_at' => now()->addDay()]);
        $this->getJson('/api/v1/admin/products')->assertOk()->assertJsonCount(4, 'data');
        $this->getJson('/api/v1/products')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.name', 'Visible');
        $this->getJson("/api/v1/farmers/{$farm->id}")->assertOk()->assertJsonCount(1, 'data.products');
    }

    public function test_admin_category_changes_are_read_by_the_customer_catalog(): void
    {
        $this->admin();
        $this->postJson('/api/v1/admin/categories', ['slug' => 'herbs', 'name' => 'Herbs', 'emoji' => '🌿'])
            ->assertCreated()->assertJsonPath('data.id', 'herbs');
        $this->patchJson('/api/v1/admin/categories/herbs', ['name' => 'Fresh herbs', 'emoji' => '🌱'])
            ->assertOk()->assertJsonPath('data.label', 'Fresh herbs');
        $this->getJson('/api/v1/categories')->assertOk()->assertJsonPath('data.0.label', 'Fresh herbs');
        $this->postJson('/api/v1/admin/categories', ['slug' => 'herbs', 'name' => 'Duplicate', 'emoji' => '🌿'])
            ->assertUnprocessable()->assertJsonValidationErrors('slug');
        $this->patchJson('/api/v1/admin/categories/herbs', ['slug' => 'changed', 'name' => 'Herbs', 'emoji' => '🌿'])
            ->assertUnprocessable()->assertJsonValidationErrors('slug');
    }

    public function test_farmer_and_admin_edits_use_the_same_product_record(): void
    {
        $farm = Farmer::factory()->create(['user_id' => User::factory()->create()->id]);
        $product = Product::factory()->for($farm)->create(['name' => 'Mango', 'price' => 2]);
        Sanctum::actingAs($farm->user);
        $this->patchJson("/api/v1/farmer/products/{$product->id}", ['price' => 3])
            ->assertOk();
        $this->getJson('/api/v1/products')->assertJsonPath('data.0.price', 3);
        $category = Category::factory()->create(['slug' => 'fresh-fruits']);
        $this->admin();
        $this->patchJson("/api/v1/admin/products/{$product->id}", [
            'name' => 'Fresh mango', 'price' => 4.5, 'category' => $category->slug,
        ])->assertOk()->assertJsonPath('data.farm', $farm->name);
        $this->getJson('/api/v1/products')->assertOk()
            ->assertJsonPath('data.0.name', 'Fresh mango')
            ->assertJsonPath('data.0.price', 4.5)
            ->assertJsonPath('data.0.category', 'fresh-fruits');
        $this->patchJson("/api/v1/admin/products/{$product->id}", ['availability' => 'out_of_stock'])->assertOk();
        $this->getJson('/api/v1/products')->assertJsonCount(0, 'data');
        $this->patchJson("/api/v1/admin/products/{$product->id}", ['availability' => 'available'])->assertOk();
        $this->getJson('/api/v1/products')->assertJsonCount(1, 'data');
    }

    public function test_invalid_updates_do_not_change_products(): void
    {
        $this->admin();
        $product = Product::factory()->create(['price' => 2]);
        $this->patchJson("/api/v1/admin/products/{$product->id}", [
            'price' => -1, 'category' => 'missing', 'name' => '',
        ])->assertUnprocessable()->assertJsonValidationErrors(['price', 'category', 'name']);
        $this->assertSame('2.00', $product->fresh()->price);
    }

    public function test_admin_flag_cannot_be_mass_assigned_and_access_can_be_revoked(): void
    {
        $user = $this->admin();
        $this->assertNotContains('is_admin', $user->getFillable());
        $this->getJson('/api/v1/auth/me')->assertJsonPath('data.is_admin', true);
        $this->artisan('admin:catalog-access', ['email' => $user->email, '--revoke' => true])->assertSuccessful();
        Sanctum::actingAs($user->fresh());
        $this->getJson('/api/v1/admin/products')->assertForbidden();
        $this->artisan('admin:catalog-access', ['email' => $user->email])->assertSuccessful();
        $this->assertTrue($user->fresh()->is_admin);
    }
}
