<?php

namespace Tests\Feature\Api\V1;

use App\Models\Farmer;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class OrderTest extends TestCase
{
    use RefreshDatabase;

    private User $customer;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-27 03:00:00', 'UTC')); // 10:00 in Phnom Penh
        $this->customer = User::factory()->create();
        Sanctum::actingAs($this->customer);
    }

    protected function tearDown(): void
    {
        Carbon::setTestNow();
        parent::tearDown();
    }

    private function product(array $overrides = []): Product
    {
        return Product::factory()->create($overrides + [
            'status' => Product::PUBLISHED,
            'price' => 1.5,
            'unit' => 'kg',
        ]);
    }

    private function checkout(array $items, array $overrides = []): array
    {
        return $overrides + [
            'payment_method' => 'cash',
            'delivery_slot' => 'today',
            'address' => ['label' => 'Home', 'line' => 'Street 271, Phnom Penh', 'phone' => '+855 12 345 678'],
            'items' => $items,
        ];
    }

    public function test_a_customer_places_a_cash_order(): void
    {
        $farm = Farmer::factory()->create();
        $mango = $this->product(['farmer_id' => $farm->id, 'name' => 'Sweet mango', 'delivery_fee' => 1, 'stock_quantity' => 10]);
        $rice = $this->product(['farmer_id' => $farm->id, 'price' => 2.4, 'delivery_fee' => 0.5]);
        $greens = $this->product(['price' => 0.8, 'unit' => 'bunch', 'delivery_fee' => 0.75]);

        $this->postJson('/api/v1/orders', $this->checkout([
            ['product_id' => $mango->id, 'quantity' => 2],
            ['product_id' => $rice->id, 'quantity' => 1],
            ['product_id' => $greens->id, 'quantity' => 2],
        ]))
            ->assertCreated()
            ->assertJsonPath('data.number', 'ORD-20261227-001')
            ->assertJsonPath('data.status', 'placed')
            ->assertJsonPath('data.payment.method', 'cash')
            ->assertJsonPath('data.payment.status', 'unpaid')
            ->assertJsonPath('data.delivery.date', '2026-12-27')
            ->assertJsonPath('data.delivery.window', '4:00 – 6:00 PM')
            ->assertJsonPath('data.address.line', 'Street 271, Phnom Penh')
            ->assertJsonCount(3, 'data.items')
            ->assertJsonPath('data.items.0.name', 'Sweet mango')
            ->assertJsonPath('data.items.0.line_total', 3)
            ->assertJsonPath('data.subtotal', 7)
            // One fee per farm: the highest one of that farm ($1.00), plus $0.75.
            ->assertJsonPath('data.delivery_fee', 1.75)
            ->assertJsonPath('data.total', 8.75);

        $this->assertSame(8.0, (float) $mango->fresh()->stock_quantity);
        $this->assertDatabaseCount('order_items', 3);
        $this->assertSame($this->customer->id, Order::first()->user_id);
    }

    public function test_order_numbers_count_up_through_the_day_and_tomorrow_is_a_day_later(): void
    {
        $product = $this->product();
        $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 1]]))->assertCreated();

        $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 1]], ['delivery_slot' => 'tomorrow']))
            ->assertCreated()
            ->assertJsonPath('data.number', 'ORD-20261227-002')
            ->assertJsonPath('data.delivery.date', '2026-12-28')
            ->assertJsonPath('data.delivery.window', '8:00 – 10:00 AM');
    }

    public function test_prices_come_from_the_server(): void
    {
        $product = $this->product(['price' => 2]);

        $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 3, 'price' => 0.01]]))
            ->assertCreated()
            ->assertJsonPath('data.total', 6);
    }

    public function test_buying_the_last_stock_marks_it_out_of_stock(): void
    {
        $product = $this->product(['stock_quantity' => 2]);

        $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 2]]))->assertCreated();

        $product->refresh();
        $this->assertSame(0.0, (float) $product->stock_quantity);
        $this->assertSame('out_of_stock', $product->availability);
        $this->assertFalse($product->is_available);
    }

    public function test_more_than_the_stock_is_refused(): void
    {
        $product = $this->product(['name' => 'Bok choy', 'unit' => 'bunch', 'stock_quantity' => 3]);

        $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 4]]))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['items' => 'Only 3 bunch of Bok choy left.']);

        $this->assertDatabaseCount('orders', 0);
        $this->assertSame(3.0, (float) $product->fresh()->stock_quantity);
    }

    public function test_paused_draft_and_sold_out_products_cannot_be_ordered(): void
    {
        foreach ([['status' => Product::PAUSED], ['status' => Product::DRAFT], ['is_available' => false]] as $state) {
            $product = $this->product($state);

            $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 1]]))
                ->assertUnprocessable()
                ->assertJsonValidationErrors('items');
        }

        $this->assertDatabaseCount('orders', 0);
    }

    public function test_only_cash_can_place_an_order_for_now(): void
    {
        $product = $this->product();

        $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 1]], ['payment_method' => 'aba_khqr']))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['payment_method' => 'not available yet']);
    }

    public function test_address_cart_and_slot_are_required(): void
    {
        $this->postJson('/api/v1/orders', [
            'payment_method' => 'cash',
            'delivery_slot' => 'next week',
            'address' => ['label' => 'Home', 'line' => '', 'phone' => 'call me'],
            'items' => [],
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['delivery_slot', 'address.line', 'address.phone', 'items']);
    }

    public function test_a_customer_sees_their_own_orders_newest_first(): void
    {
        $farm = Farmer::factory()->create(['name' => 'Sokha Farm']);
        $mango = $this->product(['farmer_id' => $farm->id, 'name' => 'Sweet mango', 'tint' => '#FFF1CC']);
        $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $mango->id, 'quantity' => 2]]))->assertCreated();
        $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $mango->id, 'quantity' => 1]]))->assertCreated();

        $someoneElse = User::factory()->create();
        Order::create([
            'number' => 'ORD-20261227-999', 'user_id' => $someoneElse->id, 'payment_method' => 'cash',
            'address_label' => 'Home', 'address_line' => 'x', 'phone' => '012345678',
            'delivery_on' => '2026-12-27', 'delivery_window' => '4:00 – 6:00 PM',
            'subtotal' => 1, 'delivery_fee' => 0, 'total' => 1,
        ]);

        $this->getJson('/api/v1/orders')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.number', 'ORD-20261227-002')
            ->assertJsonPath('data.1.number', 'ORD-20261227-001')
            ->assertJsonPath('data.1.items.0.name', 'Sweet mango')
            ->assertJsonPath('data.1.items.0.farm', 'Sokha Farm')
            ->assertJsonPath('data.1.items.0.tint', '#FFF1CC')
            ->assertJsonPath('data.1.items.0.quantity', 2)
            ->assertJsonPath('data.1.placed_at', '2026-12-27T03:00:00+00:00');
    }

    public function test_a_customer_opens_one_order_but_not_someone_elses(): void
    {
        $product = $this->product(['name' => 'Bok choy']);
        $id = $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 1]]))
            ->assertCreated()
            ->json('data.id');

        $this->getJson("/api/v1/orders/{$id}")
            ->assertOk()
            ->assertJsonPath('data.items.0.name', 'Bok choy')
            ->assertJsonPath('data.status', 'placed');

        Sanctum::actingAs(User::factory()->create());
        $this->getJson("/api/v1/orders/{$id}")->assertNotFound();
        $this->getJson('/api/v1/orders')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_orders_say_when_they_and_their_payment_changed(): void
    {
        $product = $this->product();
        $cash = $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 1]]))->json('data.id');
        $online = $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 1]]))->json('data.id');
        $order = Order::findOrFail($online);
        $order->payment()->create([
            'user_id' => $order->user_id, 'transaction_id' => 'T1', 'idempotency_key' => 'k', 'fingerprint' => 'f',
            'status' => 'paid', 'currency' => 'USD', 'expires_at' => now()->addMinutes(5), 'verified_at' => now()->addMinutes(2),
        ]);
        $this->travel(10)->minutes();
        $order->update(['status' => Order::CONFIRMED, 'payment_status' => 'paid']);

        $this->getJson("/api/v1/orders/{$online}")
            ->assertOk()
            ->assertJsonPath('data.placed_at', '2026-12-27T03:00:00+00:00')
            ->assertJsonPath('data.payment.checked_at', '2026-12-27T03:02:00+00:00')
            ->assertJsonPath('data.updated_at', '2026-12-27T03:10:00+00:00');
        $this->getJson("/api/v1/orders/{$cash}")
            ->assertOk()
            ->assertJsonPath('data.payment.checked_at', null);
    }

    public function test_listings_deleted_later_still_show_in_the_order(): void
    {
        $product = $this->product(['name' => 'Red chili']);
        $id = $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $product->id, 'quantity' => 1]]))->json('data.id');
        $product->delete();

        $this->getJson("/api/v1/orders/{$id}")
            ->assertOk()
            ->assertJsonPath('data.items.0.name', 'Red chili')
            ->assertJsonPath('data.items.0.product_id', null)
            ->assertJsonPath('data.items.0.tint', null);
    }

    public function test_guests_must_sign_in(): void
    {
        $this->app['auth']->forgetGuards();

        $this->postJson('/api/v1/orders', $this->checkout([['product_id' => $this->product()->id, 'quantity' => 1]]))
            ->assertUnauthorized();
        $this->getJson('/api/v1/orders')->assertUnauthorized();
    }
}
