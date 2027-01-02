<?php

namespace Tests\Feature\Api\V1;

use App\Models\Order;
use App\Models\PaywayPayment;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use KHQR\BakongKHQR;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class BakongTest extends TestCase
{
    use RefreshDatabase;

    private Product $mango;

    private array $answer = ['responseCode' => 1, 'errorCode' => 1, 'data' => null];

    private int $status = 200;

    protected function setUp(): void
    {
        parent::setUp();
        // PayWay is off: Bakong must work alone.
        config(['payway.enabled' => false, 'payway.lifetime' => 6, 'bakong' => [
            'offered' => true, 'base_url' => 'https://sit-api-bakong.nbc.gov.kh/v1', 'token' => $this->token(now()->addDays(30)->getTimestamp()),
            'account_id' => 'farm@aclb', 'merchant_id' => '123456', 'merchant_name' => 'FarmYerng', 'merchant_city' => 'Phnom Penh',
            'merchant_category' => '5999', 'acquiring_bank' => 'Bakong',
        ]]);
        Http::preventStrayRequests();
        Http::fake(['*/check_transaction_by_md5' => fn () => Http::response($this->answer, $this->status)]);
        $this->mango = Product::factory()->create(['status' => Product::PUBLISHED, 'price' => 1.5, 'stock_quantity' => 2, 'delivery_fee' => null]);
        Sanctum::actingAs(User::factory()->create());
    }

    private function token(int $expires): string
    {
        return 'x.'.rtrim(strtr(base64_encode(json_encode(['exp' => $expires])), '+/', '-_'), '=').'.x';
    }

    private function start(string $method = 'bakong_khqr')
    {
        return $this->postJson('/api/v1/payway/payments', [
            'payment_method' => $method,
            'delivery_slot' => 'today',
            'address' => ['label' => 'Home', 'line' => 'Street 271, Phnom Penh', 'phone' => '+855 12 345 678'],
            'items' => [['product_id' => $this->mango->id, 'quantity' => 2]],
            'idempotency_key' => 'bakong-attempt-01',
        ]);
    }

    private function paid(array $overrides = []): void
    {
        $this->answer = ['responseCode' => 0, 'errorCode' => null, 'data' => $overrides + [
            'toAccountId' => 'farm@aclb', 'currency' => 'USD', 'amount' => 3.0,
        ]];
    }

    public function test_the_qr_is_a_valid_khqr_for_this_order(): void
    {
        $response = $this->start()->assertCreated()
            ->assertJsonPath('data.provider', 'bakong')
            ->assertJsonPath('data.merchant_name', 'FarmYerng')
            ->assertJsonPath('data.checkout_url', null);

        $qr = $response->json('data.qr_string');
        $this->assertTrue(BakongKHQR::verify($qr)->isValid);
        $decoded = BakongKHQR::decode($qr)->data;
        $this->assertSame('farm@aclb', $decoded['bakongAccountID']);
        $this->assertSame(3.0, (float) $decoded['transactionAmount']);
        $this->assertSame('840', (string) $decoded['transactionCurrency']);
        Http::assertNothingSent();
    }

    public function test_the_order_is_placed_only_after_bakong_confirms(): void
    {
        $id = $this->start()->json('data.id');
        $this->getJson("/api/v1/payway/payments/{$id}")->assertJsonPath('data.status', 'pending');

        $this->paid();
        $this->getJson("/api/v1/payway/payments/{$id}")
            ->assertJsonPath('data.status', 'paid')
            ->assertJsonPath('data.order.status', 'placed');
        $md5 = PaywayPayment::sole()->gateway_data['md5'];
        Http::assertSent(fn (Request $request) => $request['md5'] === $md5 && $request->hasHeader('Authorization'));
    }

    public function test_a_wrong_amount_currency_or_account_goes_to_review(): void
    {
        foreach ([['amount' => 0.01], ['currency' => 'KHR'], ['toAccountId' => 'someone@else'], ['toAccountId' => null]] as $wrong) {
            PaywayPayment::query()->delete();
            $this->mango->refresh()->update(['stock_quantity' => 2, 'is_available' => true, 'availability' => 'available']);
            $id = $this->start()->json('data.id');
            $this->paid($wrong);
            $this->getJson("/api/v1/payway/payments/{$id}")
                ->assertJsonPath('data.status', 'review')->assertJsonPath('data.order', null);
        }
    }

    public function test_an_unpaid_qr_expires_and_a_late_payment_goes_to_review(): void
    {
        $this->start();
        $this->travel(9)->minutes();
        $this->artisan('payway:reconcile')->assertSuccessful();
        $this->assertSame('expired', PaywayPayment::sole()->status);
        $this->assertSame(Order::CANCELLED, Order::sole()->status);
        $this->assertSame(2.0, (float) $this->mango->fresh()->stock_quantity);

        $this->paid();
        $this->travel(6)->minutes();
        $this->artisan('payway:reconcile')->assertSuccessful();
        $this->assertSame('review', PaywayPayment::sole()->status);
    }

    public function test_an_outage_or_refused_token_never_cancels_the_order(): void
    {
        $id = $this->start()->json('data.id');
        $this->travel(9)->minutes();
        foreach ([[503, 20], [401, 6], [200, 6]] as [$this->status, $code]) {
            $this->answer = ['responseCode' => 1, 'errorCode' => $code, 'data' => null];
            $this->getJson("/api/v1/payway/payments/{$id}")->assertStatus(503);
        }
        $this->assertSame('pending', PaywayPayment::sole()->status);
        $this->assertSame(0.0, (float) $this->mango->fresh()->stock_quantity);
    }

    public function test_turning_bakong_off_hides_it_but_still_checks_started_payments(): void
    {
        $id = $this->start()->assertCreated()->json('data.id');
        config(['bakong.offered' => false]);

        $this->getJson('/api/v1/payway/methods')->assertJsonPath('data.methods', []);
        $this->start()->assertStatus(503);
        $this->getJson("/api/v1/payway/payments/{$id}")->assertOk();
        Http::assertSentCount(1);

        // Nor does it come back through PayWay.
        config(['payway.enabled' => true, 'payway.api_key' => 'key', 'payway.merchant_id' => 'shop', 'payway.currency' => 'USD']);
        $this->assertNotContains('bakong_khqr', $this->getJson('/api/v1/payway/methods')->json('data.methods'));
    }

    public function test_bakong_is_offered_only_while_payments_can_be_confirmed(): void
    {
        $this->getJson('/api/v1/payway/methods')->assertJsonPath('data.methods', ['bakong_khqr']);
        $this->start('aba_khqr')->assertStatus(503);

        foreach ([['token' => ''], ['token' => $this->token(now()->subDay()->getTimestamp())], ['base_url' => 'https://example.com']] as $bad) {
            config(['bakong' => $bad + config('bakong')]);
            $this->getJson('/api/v1/payway/methods')->assertJsonPath('data.methods', []);
            config(['bakong.token' => $this->token(now()->addDay()->getTimestamp())]);
        }
        config(['bakong.token' => '']);
        $this->start()->assertStatus(503);
    }
}
