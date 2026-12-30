<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class AdminWebTest extends TestCase
{
    use RefreshDatabase;

    private function admin(): User
    {
        $user = User::factory()->create();
        $user->forceFill(['is_admin' => true])->save();

        return $user;
    }

    public function test_home_renders_dashboard_sign_in_without_private_data(): void
    {
        Product::factory()->create(['name' => 'Private draft', 'status' => Product::DRAFT]);
        $this->get('/')->assertOk()->assertSee('FarmYerng')->assertSee('Sign in to dashboard')
            ->assertDontSee('Private draft')->assertSee('admin/dashboard.css');
        foreach (['products', 'categories', 'orders', 'farmers'] as $section) {
            $this->get("/admin/{$section}")->assertRedirect('/');
        }
    }

    public function test_only_verified_admins_can_sign_in_and_logout(): void
    {
        $user = $this->admin();
        $user->update(['password' => 'AdminPass123!']);
        $this->post('/admin/login', ['email' => $user->email, 'password' => 'wrong'])->assertSessionHasErrors('email');
        $this->assertGuest();
        $this->post('/admin/login', ['email' => $user->email, 'password' => 'AdminPass123!'])->assertRedirect('/');
        $this->assertAuthenticatedAs($user);
        $this->post('/admin/logout')->assertRedirect('/');
        $this->assertGuest();
        $user->forceFill(['is_admin' => false])->save();
        $this->post('/admin/login', ['email' => $user->email, 'password' => 'AdminPass123!'])->assertSessionHasErrors('email');
        $this->assertGuest();
        $user->forceFill(['is_admin' => true, 'email_verified_at' => null])->save();
        $this->post('/admin/login', ['email' => $user->email, 'password' => 'AdminPass123!'])->assertSessionHasErrors('email');
        $this->assertGuest();
    }

    public function test_overview_uses_real_paid_non_cancelled_orders(): void
    {
        Carbon::setTestNow('2026-12-28 06:00:00');
        try {
            $admin = $this->admin();
            Product::factory()->create();
            foreach ([['paid', 'delivered', 25], ['unpaid', 'placed', 80], ['paid', 'cancelled', 90]] as $i => [$payment, $status, $total]) {
                Order::create(['number' => 'WEB-'.($i + 1), 'user_id' => $admin->id,
                    'status' => $status, 'payment_method' => 'cash', 'payment_status' => $payment,
                    'address_label' => 'Home', 'address_line' => 'Test address', 'phone' => '+85512345678',
                    'delivery_on' => '2026-12-28', 'delivery_window' => 'Afternoon',
                    'subtotal' => $total, 'delivery_fee' => 0, 'total' => $total]);
            }
            $this->actingAs($admin)->get('/')->assertOk()->assertViewHas('revenue', 25.0)
                ->assertViewHas('orderCount', 3)->assertViewHas('productCount', 1)
                ->assertViewHas('pendingCount', 1)->assertSee('WEB-1')->assertDontSee('Sign in to dashboard');
            $this->get('/?period=month')->assertOk()->assertViewHas('series', fn ($series) => $series->count() === 6 && $series->sum('total') === 25.0);
            $this->get('/admin/orders?status=placed')->assertOk()->assertSee('WEB-2')->assertDontSee('WEB-1')->assertDontSee('WEB-3');
        } finally {
            Carbon::setTestNow();
        }
    }

    public function test_admin_can_browse_search_and_edit_shared_catalog(): void
    {
        $admin = $this->admin();
        $product = Product::factory()->create(['name' => 'Mango basket']);
        $other = Product::factory()->create(['name' => 'Rice bundle']);
        $this->actingAs($admin);
        foreach (['products', 'categories', 'farmers', 'orders'] as $section) {
            $this->get("/admin/{$section}")->assertOk();
        }
        $this->get('/admin/products?q=Mango')->assertSee('Mango basket')->assertDontSee('Rice bundle');
        $this->post('/admin/categories', ['slug' => 'fresh-herbs', 'name' => 'Fresh herbs', 'emoji' => '🌿', 'sort_order' => 1])
            ->assertRedirect('/admin/categories')->assertSessionHas('status');
        $category = Category::where('slug', 'fresh-herbs')->firstOrFail();
        $this->patch("/admin/categories/{$category->slug}", ['name' => 'Garden herbs', 'emoji' => '🌱'])
            ->assertRedirect('/admin/categories');
        $this->patch("/admin/products/{$product->id}", ['name' => 'Golden mango', 'price' => 3.75,
            'category' => $category->slug, 'availability' => 'available'])->assertRedirect('/admin/products');
        $this->getJson("/api/v1/products/{$product->id}")->assertJsonPath('data.name', 'Golden mango')->assertJsonPath('data.price', 3.75);
        $this->getJson('/api/v1/categories')->assertJsonFragment(['label' => 'Garden herbs']);
        $this->from('/admin/products')->patch("/admin/products/{$product->id}", ['price' => -1])
            ->assertRedirect('/admin/products')->assertSessionHasErrors('price');
    }

    public function test_non_admin_and_revoked_accounts_cannot_modify_catalog(): void
    {
        $product = Product::factory()->create();
        $user = User::factory()->create();
        $this->actingAs($user)->get('/admin/products')->assertForbidden();
        $this->patch("/admin/products/{$product->id}", ['price' => 1])->assertForbidden();
        $this->post('/admin/categories', ['slug' => 'test', 'name' => 'Test', 'emoji' => '🌱'])->assertForbidden();
        $admin = $this->admin();
        $this->actingAs($admin)->get('/admin/products')->assertOk();
        $admin->forceFill(['is_admin' => false])->save();
        $this->get('/admin/products')->assertForbidden();
        $this->get('/')->assertOk()->assertSee('Sign in to dashboard');
    }
}
