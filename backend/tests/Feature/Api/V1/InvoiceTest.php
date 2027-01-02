<?php

namespace Tests\Feature\Api\V1;

use App\Models\Category;
use App\Models\Order;
use App\Models\PaywayPayment;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class InvoiceTest extends TestCase
{
    use RefreshDatabase;

    private User $customer;

    protected function setUp(): void
    {
        parent::setUp();
        $this->customer = User::factory()->create(['name' => 'Sokha', 'email' => 'sokha@example.com']);
        Sanctum::actingAs($this->customer);
    }

    private function order(array $overrides = [], ?User $user = null): Order
    {
        static $n = 0;
        $n++;
        $order = ($user ?? $this->customer)->orders()->create($overrides + [
            'number' => sprintf('ORD-20261219-%03d', $n),
            'status' => 'placed', 'payment_method' => 'aba_khqr', 'payment_status' => 'paid',
            'address_label' => 'Home', 'address_line' => 'Street 271', 'phone' => '+85512345678',
            'delivery_on' => '2026-12-19', 'delivery_window' => '4:00 – 6:00 PM',
            'subtotal' => 3, 'delivery_fee' => 1, 'total' => 4,
        ]);
        $product = Product::factory()->create(['category_id' => Category::factory()->create(['name' => 'Fruits'])->id]);
        $order->items()->create([
            'product_id' => $product->id, 'farmer_id' => $product->farmer_id, 'name' => 'Sweet mango', 'emoji' => '🥭',
            'unit' => 'kg', 'unit_price' => 1.5, 'quantity' => 2, 'line_total' => 3,
        ]);

        return $order;
    }

    private function pay(Order $order, array $overrides = []): PaywayPayment
    {
        return PaywayPayment::create($overrides + [
            'order_id' => $order->id, 'user_id' => $order->user_id, 'transaction_id' => 'TXN'.$order->id,
            'idempotency_key' => 'key-'.$order->id, 'fingerprint' => 'f', 'status' => 'paid', 'currency' => 'USD',
            'expires_at' => '2026-12-19 05:00:00', 'verified_at' => '2026-12-19 04:45:00',
        ]);
    }

    public function test_a_paid_order_has_an_invoice(): void
    {
        $order = $this->order(['number' => 'ORD-20261219-001']);
        $payment = $this->pay($order);

        foreach (['/api/v1/invoices' => 'data.0.', "/api/v1/invoices/{$order->id}" => 'data.'] as $url => $at) {
            $this->getJson($url)->assertOk()
                ->assertJsonPath($at.'number', 'ORD-20261219-001')
                ->assertJsonPath($at.'invoice.number', 'INV-20261219-001')
                ->assertJsonPath($at.'invoice.status', 'paid')
                ->assertJsonPath($at.'invoice.paid_at', '2026-12-19T04:45:00+00:00')
                ->assertJsonPath($at.'invoice.payment_id', $payment->id)
                ->assertJsonPath($at.'invoice.transaction_id', $payment->transaction_id)
                ->assertJsonPath($at.'invoice.provider', 'payway')
                ->assertJsonPath($at.'customer.name', 'Sokha')
                ->assertJsonPath($at.'customer.email', 'sokha@example.com')
                ->assertJsonPath($at.'items.0.name', 'Sweet mango')
                ->assertJsonPath($at.'items.0.category', 'Fruits')
                ->assertJsonPath($at.'total', 4);
        }
    }

    #[DataProvider('unpaid')]
    public function test_an_order_without_payment_has_no_invoice(string $status, string $payment, string $expected): void
    {
        $this->order(['status' => $status, 'payment_status' => $payment]);

        $this->getJson('/api/v1/invoices')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.invoice.status', $expected)
            ->assertJsonPath('data.0.invoice.number', null)
            ->assertJsonPath('data.0.invoice.paid_at', null);
    }

    public static function unpaid(): array
    {
        return [
            'cash on delivery' => ['placed', 'unpaid', 'pending'],
            'waiting for the bank' => ['awaiting_payment', 'pending', 'pending'],
            'in review' => ['payment_review', 'review', 'pending'],
            'failed' => ['cancelled', 'failed', 'failed'],
            'expired' => ['cancelled', 'expired', 'failed'],
            'cancelled before paying' => ['cancelled', 'unpaid', 'failed'],
        ];
    }

    public function test_a_refunded_order_keeps_its_invoice(): void
    {
        $this->order(['number' => 'ORD-20261210-001', 'payment_status' => 'refunded']);

        $this->getJson('/api/v1/invoices')->assertOk()
            ->assertJsonPath('data.0.invoice.status', 'refunded')
            ->assertJsonPath('data.0.invoice.number', 'INV-20261210-001');
    }

    public function test_sample_and_bakong_payments_are_not_called_payway(): void
    {
        $this->pay($this->order(), ['gateway_data' => ['provider' => 'bakong']]);
        $this->pay($this->order(), ['gateway_data' => ['test' => true]]);

        $this->getJson('/api/v1/invoices')->assertOk()
            ->assertJsonPath('data.0.invoice.provider', 'test')
            ->assertJsonPath('data.1.invoice.provider', 'bakong');
    }

    public function test_an_invoice_survives_its_product_being_deleted(): void
    {
        $order = $this->order();
        $order->items()->update(['product_id' => null]);

        $this->getJson('/api/v1/invoices')->assertOk()
            ->assertJsonPath('data.0.items.0.name', 'Sweet mango')
            ->assertJsonPath('data.0.items.0.category', null);
    }

    public function test_invoices_are_private(): void
    {
        $theirs = $this->order([], User::factory()->create());

        $this->getJson('/api/v1/invoices')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/invoices/{$theirs->id}")->assertNotFound();

        $this->app['auth']->forgetGuards();
        $this->getJson('/api/v1/invoices')->assertUnauthorized();
    }
}
