<?php

namespace Tests\Feature\Api\V1;

use App\Models\Farmer;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class FarmerDashboardTest extends TestCase
{
    use RefreshDatabase;

    public function test_a_farmer_sees_their_own_product_counts(): void
    {
        Carbon::setTestNow('2026-12-25 10:00:00'); // a Friday
        $user = User::factory()->create();
        $farmer = Farmer::factory()->create(['user_id' => $user->id, 'name' => 'Sokha Farm']);
        Product::factory()->count(3)->for($farmer)->create();
        Product::factory()->unavailable()->for($farmer)->create();
        Product::factory()->count(2)->create(); // another farm's products
        Sanctum::actingAs($user);

        $this->getJson('/api/v1/farmer/dashboard')
            ->assertOk()
            ->assertJsonPath('data.farm.id', $farmer->id)
            ->assertJsonPath('data.farm.name', 'Sokha Farm')
            ->assertJsonPath('data.products.total', 4)
            ->assertJsonPath('data.products.active', 3)
            ->assertJsonPath('data.orders.total', 0)
            ->assertJsonPath('data.orders.recent', [])
            ->assertJsonPath('data.stock', null)
            ->assertJsonCount(6, 'data.sales.overview.daily')
            ->assertJsonCount(7, 'data.sales.overview.weekly')
            ->assertJsonCount(6, 'data.sales.overview.monthly')
            ->assertJsonPath('data.sales.overview.weekly.0.label', 'Sat')
            ->assertJsonPath('data.sales.overview.weekly.6.label', 'Fri')
            ->assertJsonPath('data.sales.overview.monthly.5.label', 'Dec')
            ->assertJsonPath('data.sales.overview.daily.0.label', '12am');
    }

    public function test_a_customer_is_refused(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->getJson('/api/v1/farmer/dashboard')->assertForbidden();
    }

    public function test_a_guest_must_sign_in(): void
    {
        $this->getJson('/api/v1/farmer/dashboard')->assertUnauthorized();
    }
}
