<?php

namespace Tests\Feature\Api\V1;

use App\Models\Order;
use App\Models\PaywayPayment;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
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
                .base64_encode('https://api.test/api/payway/callback')
                .base64_encode('{"android_scheme":"farmyerng://payment-return","ios_scheme":"farmyerng://payment-return"}').'USD'.'6'.'template3_color';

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

    public function test_an_outage_says_no_qr_was_made_and_logs_why(): void
    {
        Log::spy();
        $this->down = true;

        $this->start()->assertStatus(503)->assertJsonPath('message', fn (string $message) => str_contains($message, 'no QR was created')
            && str_contains($message, 'cash on delivery'));

        Log::shouldHaveReceived('warning')->once()
            ->with('PayWay did not answer', ['endpoint' => 'generate-qr', 'reason' => 'HTTP 502']);
    }

    public function test_a_retry_after_an_outage_shows_the_qr_for_the_same_order(): void
    {
        $this->down = true;
        $this->start()->assertStatus(503);

        $this->down = false;
        $this->start()->assertCreated()->assertJsonPath('data.qr_image', 'data:image/png;base64,AA==');
        $this->assertDatabaseCount('orders', 1);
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

    public function test_aba_pay_gets_the_link_that_opens_aba_mobile(): void
    {
        $this->qr += ['app_store' => 'https://apps.apple.com/aba', 'play_store' => 'https://play.google.com/aba'];

        $this->start(['payment_method' => 'aba_pay'])->assertCreated()
            ->assertJsonPath('data.method', 'aba_pay')
            ->assertJsonPath('data.aba_deeplink', 'abamobilebank://pay')
            ->assertJsonPath('data.aba_app_store', 'https://apps.apple.com/aba')
            ->assertJsonPath('data.aba_play_store', 'https://play.google.com/aba');
        Http::assertSent(fn (Request $request) => $request['payment_option'] === 'abapay_khqr');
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

    private function useTestMode(): void
    {
        $this->app['env'] = 'local';
        config(['payway.test_mode' => true]);
    }

    public function test_local_test_mode_pays_a_sample_qr_without_payway(): void
    {
        $this->useTestMode();
        $id = $this->start()->assertCreated()
            ->assertJsonPath('data.is_test', true)
            ->assertJsonPath('data.checkout_url', null)
            ->assertJsonPath('data.aba_deeplink', null)
            ->json('data.id');
        $this->assertStringStartsWith('data:image/png;base64,iVBOR', PaywayPayment::sole()->gateway_data['qrImage']);
        $this->getJson("/api/v1/payway/payments/{$id}")->assertJsonPath('data.status', 'pending');

        $this->postJson("/api/v1/payway/payments/{$id}/test-pay")->assertOk()
            ->assertJsonPath('data.status', 'paid')
            ->assertJsonPath('data.order.status', 'placed')
            ->assertJsonPath('data.order.payment.status', 'paid');
        $this->postJson("/api/v1/payway/payments/{$id}/test-pay")->assertOk();
        Http::assertNothingSent();
    }

    public function test_aba_pay_uses_the_sample_qr_in_test_mode(): void
    {
        $this->useTestMode();

        $this->start(['payment_method' => 'aba_pay'])->assertCreated()
            ->assertJsonPath('data.is_test', true)
            ->assertJsonPath('data.aba_deeplink', null);
        Http::assertNothingSent();
    }

    public function test_an_unpaid_sample_payment_expires_even_after_test_mode_is_off(): void
    {
        $this->useTestMode();
        $id = $this->start()->json('data.id');
        config(['payway.test_mode' => false]);

        $this->postJson("/api/v1/payway/payments/{$id}/test-pay")->assertNotFound();
        $this->travel(9)->minutes();
        $this->artisan('payway:reconcile')->assertSuccessful();

        $this->assertSame('expired', PaywayPayment::sole()->status);
        $this->assertSame(2.0, (float) $this->mango->fresh()->stock_quantity);
        Http::assertNothingSent();
    }

    public function test_test_mode_is_ignored_when_deployed_or_live(): void
    {
        foreach ([['production', 'https://checkout-sandbox.payway.com.kh'], ['local', 'https://checkout.payway.com.kh']] as $i => [$env, $url]) {
            $this->mango->refresh()->update(['stock_quantity' => 2, 'is_available' => true, 'availability' => 'available']);
            $this->app['env'] = $env;
            config(['payway.test_mode' => true, 'payway.base_url' => $url]);

            $id = $this->start(['idempotency_key' => "guarded-attempt-0{$i}", 'delivery_slot' => $i ? 'tomorrow' : 'today'])
                ->assertCreated()->assertJsonPath('data.is_test', false)->json('data.id');
            $this->postJson("/api/v1/payway/payments/{$id}/test-pay")->assertNotFound();
        }
    }

    public function test_test_mode_cannot_pay_real_or_other_peoples_payments(): void
    {
        $real = $this->start()->json('data.id');
        $this->useTestMode();
        $this->postJson("/api/v1/payway/payments/{$real}/test-pay")->assertNotFound();
        $this->assertSame('pending', PaywayPayment::sole()->status);

        $this->mango->refresh()->update(['stock_quantity' => 2, 'is_available' => true, 'availability' => 'available']);
        $sample = $this->start(['idempotency_key' => 'sample-attempt-01', 'delivery_slot' => 'tomorrow'])->json('data.id');
        Sanctum::actingAs(User::factory()->create());
        $this->postJson("/api/v1/payway/payments/{$sample}/test-pay")->assertNotFound();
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
