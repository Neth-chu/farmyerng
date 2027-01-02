<?php

namespace Tests\Feature\Api\V1;

use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PopularProductsTest extends TestCase
{
    use RefreshDatabase;

    private function product(string $name, string $status = Product::PUBLISHED): Product
    {
        return Product::factory()->create(['name' => $name, 'status' => $status]);
    }

    private function order(Product $product, string $status = Order::PLACED): void
    {
        $order = User::factory()->create()->orders()->create([
            'number' => 'ORD-'.fake()->unique()->numerify('########'),
            'status' => $status,
            'payment_method' => 'cash',
            'address_label' => 'Home',
            'address_line' => 'Street 271, Phnom Penh',
            'phone' => '+85512345678',
            'delivery_on' => '2026-12-27',
            'delivery_window' => Order::WINDOWS['today'],
            'subtotal' => 1, 'delivery_fee' => 0, 'total' => 1,
        ]);
        $order->items()->create([
            'product_id' => $product->id, 'farmer_id' => $product->farmer_id, 'name' => $product->name,
            'unit' => 'kg', 'unit_price' => 1, 'quantity' => 1, 'line_total' => 1,
        ]);
    }

    public function test_the_most_ordered_products_come_first(): void
    {
        [$mango, $rice] = [$this->product('Mango'), $this->product('Rice')];
        $this->product('Never ordered');
        $this->order($mango);
        $this->order($mango, Order::DELIVERED);
        $this->order($rice);

        $names = $this->getJson('/api/v1/products?sort=popular')->assertOk()->json('data.*.name');

        $this->assertSame(['Mango', 'Rice'], $names);
    }

    public function test_cancelled_orders_and_hidden_products_do_not_count(): void
    {
        $this->order($this->product('Cancelled'), Order::CANCELLED);
        $this->order($this->product('Draft', 'draft'));

        $this->getJson('/api/v1/products?sort=popular')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_an_unknown_sort_is_refused(): void
    {
        $this->getJson('/api/v1/products?sort=cheapest')->assertJsonValidationErrors('sort');
    }
}
