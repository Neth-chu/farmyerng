<?php

namespace Tests\Feature\Api\V1;

use App\Models\Order;
use App\Models\PaywayPayment;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class PaywayTest extends TestCase
{
    use RefreshDatabase;

    private User $customer;

    private Product $mango;

    /** What check-transaction-2 answers. */
    private array $check = ['status' => ['code' => '6', 'message' => 'Transaction not found']];

    private array $qr = ['status' => ['code' => '0'], 'qrImage' => 'data:image/png;base64,AA==', 'abapay_deeplink' => 'abamobilebank://pay'];

    /** PayWay answers 502 to everything. */
    private bool $down = false;

    protected function setUp(): void
    {
        parent::setUp();
        config(['payway' => [
            'enabled' => true, 'base_url' => 'https://checkout-sandbox.payway.com.kh', 'merchant_id' => 'shop',
            'api_key' => 'secret', 'currency' => 'USD', 'callback_url' => 'https://api.test/api/payway/callback',
            'lifetime' => 6, 'qr_template' => 'template3_color',
        ]]);
        Http::preventStrayRequests();
        Http::fake([
            '*/generate-qr' => fn () => $this->down ? Http::response('error code: 502', 502) : Http::response($this->qr),
            '*/check-transaction-2' => fn () => $this->down ? Http::response('error code: 502', 502) : Http::response($this->check),
        ]);
        $this->customer = User::factory()->create();
        $this->mango = Product::factory()->create(['status' => Product::PUBLISHED, 'price' => 1.5, 'stock_quantity' => 2, 'delivery_fee' => null]);
        Sanctum::actingAs($this->customer);
    }

    private function start(array $overrides = [])
    {
        return $this->postJson('/api/v1/payway/payments', $overrides + [
            'payment_method' => 'aba_khqr',
            'delivery_slot' => 'today',
            'address' => ['label' => 'Home', 'line' => 'Street 271, Phnom Penh', 'phone' => '+855 12 345 678'],
            'items' => [['product_id' => $this->mango->id, 'quantity' => 2]],
            'idempotency_key' => 'first-attempt-0001',
        ]);
    }

    private function approve(array $overrides = []): void
    {
        $this->check = ['status' => ['code' => '00'], 'data' => $overrides + [
            'payment_status' => 'APPROVED', 'payment_status_code' => 0, 'original_amount' => 3,
            'payment_amount' => 3, 'refund_amount' => 0, 'payment_currency' => 'USD',
        ]];
    }

    public function test_a_khqr_payment_reserves_stock_and_waits(): void
    {
        $this->start()
            ->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.amount', 3)
            ->assertJsonPath('data.qr_image', 'data:image/png;base64,AA==')
            ->assertJsonPath('data.order', null);

        $this->assertSame(0.0, (float) $this->mango->fresh()->stock_quantity);
        $this->getJson('/api/v1/orders')->assertJsonCount(0, 'data');

        $payment = PaywayPayment::sole();
        Http::assertSent(function (Request $request) use ($payment) {
            $signed = $request['req_time'].'shop'.$payment->transaction_id.'3.00'.'purchase'.'abapay_khqr'
                .base64_encode('https://api.test/api/payway/callback').'USD'.'6'.'template3_color';

            return $request['hash'] === base64_encode(hash_hmac('sha512', $signed, 'secret', true));
        });
    }

    public function test_an_approved_payment_places_the_order(): void
    {
        $id = $this->start()->json('data.id');
        $this->approve();

        $this->getJson("/api/v1/payway/payments/{$id}")
            ->assertOk()
            ->assertJsonPath('data.status', 'paid')
            ->assertJsonPath('data.order.status', 'placed')
            ->assertJsonPath('data.order.payment.status', 'paid');
        $this->getJson('/api/v1/orders')->assertJsonCount(1, 'data');
    }

    public function test_a_wrong_amount_or_refund_goes_to_review(): void
    {
        foreach ([['payment_amount' => 0.01], ['refund_amount' => 1], ['payment_currency' => 'KHR']] as $i => $wrong) {
            $this->mango->refresh()->update(['stock_quantity' => 2, 'is_available' => true, 'availability' => 'available']);
            $id = $this->start(['idempotency_key' => "review-attempt-000{$i}"])->json('data.id');
            $this->approve($wrong);
            $this->getJson("/api/v1/payway/payments/{$id}")
                ->assertJsonPath('data.status', 'review')
                ->assertJsonPath('data.order', null);
        }
    }

    public function test_repeating_a_request_does_not_order_twice(): void
    {
        $id = $this->start()->json('data.id');
        $this->start()->assertJsonPath('data.id', $id);
        $this->start(['idempotency_key' => 'another-session-01'])->assertJsonPath('data.id', $id);
        $this->start(['delivery_slot' => 'tomorrow'])->assertConflict();

        $this->assertDatabaseCount('orders', 1);
    }

    public function test_an_unpaid_payment_expires_and_returns_stock_once(): void
    {
        $this->start();
        $this->travel(9)->minutes();
        $this->artisan('payway:reconcile')->assertSuccessful();
        $this->travel(6)->minutes();
        $this->artisan('payway:reconcile')->assertSuccessful();

        $this->assertSame('expired', PaywayPayment::sole()->status);
        $this->assertSame(Order::CANCELLED, Order::sole()->status);
        $this->mango->refresh();
        $this->assertSame(2.0, (float) $this->mango->stock_quantity);
        $this->assertTrue($this->mango->is_available);
    }

    public function test_a_payment_without_a_qr_returns_stock_during_an_outage(): void
    {
        $this->down = true;
        $this->start()->assertStatus(503);
        $this->artisan('payway:reconcile')->assertSuccessful();
        $this->assertSame(0.0, (float) $this->mango->fresh()->stock_quantity, 'still inside its 6 minutes');

        $this->travel(9)->minutes();
        $this->artisan('payway:reconcile')->assertSuccessful();
        $this->travel(6)->minutes();
        $this->artisan('payway:reconcile')->assertSuccessful();

        $this->assertSame('expired', PaywayPayment::sole()->status);
        $this->assertSame(Order::CANCELLED, Order::sole()->status);
        $this->mango->refresh();
        $this->assertSame(2.0, (float) $this->mango->stock_quantity);
        $this->assertTrue($this->mango->is_available);
    }

    public function test_payments_the_customer_could_have_paid_keep_stock_during_an_outage(): void
    {
        foreach (['aba_khqr', 'card'] as $i => $method) {
            $this->down = false;
            $this->mango->refresh()->update(['stock_quantity' => 2, 'is_available' => true, 'availability' => 'available']);
            $this->start(['payment_method' => $method, 'idempotency_key' => "outage-attempt-000{$i}"])->assertCreated();

            $this->down = true;
            $this->travel(9)->minutes();
            $this->artisan('payway:reconcile')->assertSuccessful();

            $this->assertSame('pending', PaywayPayment::latest('id')->first()->status);
            $this->assertSame(0.0, (float) $this->mango->fresh()->stock_quantity);
        }
    }

    public function test_the_callback_is_checked_with_payway_not_trusted(): void
    {
        $this->start();
        $claim = ['tran_id' => PaywayPayment::sole()->transaction_id, 'status' => 0, 'apv' => '123'];

        $this->postJson('/api/payway/callback', $claim)->assertOk();
        $this->assertSame('pending', PaywayPayment::sole()->status);

        $this->approve();
        $this->postJson('/api/payway/callback', $claim)->assertOk();
        $this->assertSame('paid', PaywayPayment::sole()->status);
    }

    public function test_cards_open_a_signed_hosted_page(): void
    {
        $url = $this->start(['payment_method' => 'card'])->assertJsonPath('data.qr_image', null)->json('data.checkout_url');

        $this->get($url)->assertOk()
            ->assertSee('https://checkout-sandbox.payway.com.kh/api/payment-gateway/v1/payments/purchase')
            ->assertSee('value="cards"', false)
            ->assertDontSee('secret');
        $this->get(strtok($url, '?'))->assertForbidden();
    }

    public function test_a_refused_qr_is_reported(): void
    {
        $this->qr = ['status' => ['code' => '1', 'message' => 'Wrong hash']];
        $this->start()->assertUnprocessable()->assertJsonValidationErrors('payment');
    }

    public function test_payments_are_private_and_need_payway_on(): void
    {
        $id = $this->start()->json('data.id');
        Sanctum::actingAs(User::factory()->create());
        $this->getJson("/api/v1/payway/payments/{$id}")->assertNotFound();

        $this->getJson('/api/v1/payway/methods')->assertJsonCount(6, 'data.methods');
        config(['payway.enabled' => false]);
        $this->getJson('/api/v1/payway/methods')->assertJsonCount(0, 'data.methods');
        $this->start()->assertStatus(503);
    }
}
