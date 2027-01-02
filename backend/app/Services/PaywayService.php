<?php

namespace App\Services;

use App\Models\Order;
use App\Models\PaywayPayment;
use App\Models\Product;
use App\Models\User;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class PaywayService
{
    public const METHODS = ['aba_khqr', 'bakong_khqr', 'card', 'aba_pay', 'wechat', 'alipay'];

    /** Paid with a QR or the ABA Mobile link, so nothing opens before PayWay answers. */
    private const QR_METHODS = ['aba_khqr', 'bakong_khqr', 'aba_pay'];

    /** ABA Mobile's way back to the app; the app's manifest accepts this link. */
    private const RETURN_LINK = 'farmyerng://payment-return';

    public function __construct(private readonly BakongService $bakong) {}

    /** The ways to pay online that work with the current settings. */
    public function methods(): array
    {
        return array_values(array_filter(self::METHODS, fn (string $method) => $method === 'bakong_khqr'
            ? config('bakong.offered') && ($this->enabled() || $this->bakong->enabled())
            : $this->enabled()));
    }

    public function enabled(): bool
    {
        return config('payway.enabled') && config('payway.api_key') && config('payway.merchant_id')
            && config('payway.currency') === 'USD';
    }

    /**
     * Sample ABA KHQR payments, for when the PayWay sandbox is down. Never on
     * a deployed server or with the live PayWay host.
     */
    public function testMode(): bool
    {
        return config('payway.test_mode') && app()->environment('local')
            && rtrim((string) config('payway.base_url'), '/') === 'https://checkout-sandbox.payway.com.kh';
    }

    /** Marks a sample payment as paid. Real payments are paid only when PayWay says so. */
    public function payTest(PaywayPayment $payment): PaywayPayment
    {
        abort_unless($this->testMode(), 404);

        return DB::transaction(function () use ($payment) {
            $payment = PaywayPayment::with('order')->lockForUpdate()->findOrFail($payment->id);
            abort_unless($payment->isTest(), 404);
            if ($payment->status === 'paid') {
                return $payment;
            }
            abort_unless($payment->status === 'pending' && $payment->expires_at->isFuture(), 409, 'This test payment has expired. Return to checkout to try again.');
            $payment->update(['status' => 'paid', 'verified_at' => now()]);
            $payment->order->update(['status' => Order::PLACED, 'payment_status' => 'paid']);

            return $payment;
        });
    }

    private function baseUrl(): string
    {
        $url = rtrim((string) config('payway.base_url'), '/');
        abort_unless(in_array($url, ['https://checkout-sandbox.payway.com.kh', 'https://checkout.payway.com.kh'], true), 503, 'Invalid PayWay host configuration.');

        return $url;
    }

    public function start(User $user, array $data): PaywayPayment
    {
        abort_unless(in_array($data['payment_method'], $this->methods(), true), 503, 'Online payments are unavailable. Please choose cash on delivery.');
        $key = $data['idempotency_key'];
        unset($data['idempotency_key']);
        $fingerprint = hash('sha256', json_encode($data, JSON_THROW_ON_ERROR));
        $payment = DB::transaction(function () use ($user, $data, $key, $fingerprint) {
            // Serializes duplicate taps and retries for this customer, including new client sessions.
            User::whereKey($user->id)->lockForUpdate()->firstOrFail();
            $existing = PaywayPayment::where('user_id', $user->id)->where('idempotency_key', $key)->first();
            if ($existing) {
                abort_unless(hash_equals($existing->fingerprint, $fingerprint), 409, 'This payment request belongs to a different cart.');

                return $existing;
            }
            $existing = PaywayPayment::where('user_id', $user->id)->where('fingerprint', $fingerprint)
                ->where('status', 'pending')->latest('id')->first();
            if ($existing) {
                return $existing;
            }
            $order = app(OrderService::class)->place($user, $data, pendingPayment: true);

            return PaywayPayment::create([
                'user_id' => $user->id, 'order_id' => $order->id,
                'status' => 'pending', 'transaction_id' => strtoupper(Str::random(20)),
                'idempotency_key' => $key, 'fingerprint' => $fingerprint,
                'currency' => 'USD', 'expires_at' => now()->addMinutes(config('payway.lifetime')),
            ]);
        });
        if ($payment->status !== 'pending' || $payment->expires_at->isPast()) {
            return $this->verify($payment);
        }

        // Only one initialization request per transaction at a time.
        return DB::transaction(function () use ($payment) {
            $payment = PaywayPayment::with('order')->lockForUpdate()->findOrFail($payment->id);
            // It may have been given up while this request waited for the lock.
            if ($payment->gateway_data !== null || $payment->status !== 'pending' || $payment->expires_at->isPast()) {
                return $payment;
            }
            if ($this->testMode() && in_array($payment->order->payment_method, ['aba_khqr', 'aba_pay'], true)) {
                $payment->gateway_data = [
                    'test' => true,
                    'qrImage' => 'data:image/png;base64,'.base64_encode(file_get_contents(resource_path('payway/test-qr.png'))),
                ];
            } elseif ($payment->order->payment_method === 'bakong_khqr' && $this->bakong->enabled()) {
                $payment->gateway_data = $this->bakong->qr($payment);
            } elseif (in_array($payment->order->payment_method, self::QR_METHODS, true)) {
                $fields = $this->qrFields($payment);
                $response = $this->post('generate-qr', $fields);
                if (! in_array((string) data_get($response, 'status.code'), ['0', '00'], true)
                    || ! is_string($response['qrImage'] ?? null)) {
                    // The status only: never the signed request or the QR.
                    Log::warning('PayWay refused a QR', ['payment' => $payment->id, 'code' => data_get($response, 'status.code'), 'message' => data_get($response, 'status.message')]);
                    throw ValidationException::withMessages(['payment' => 'PayWay could not create the QR. Check merchant access or retry this payment.']);
                }
                $payment->gateway_data = array_intersect_key($response, array_flip(['qrImage', 'qrString', 'abapay_deeplink', 'app_store', 'play_store']));
            } else {
                $payment->gateway_data = ['hosted' => true];
            }
            $payment->save();

            return $payment;
        });
    }

    private function sign(array $fields, array $order): string
    {
        $text = '';
        foreach ($order as $key) {
            $value = $fields[$key] ?? '';
            $text .= is_array($value) ? implode(',', $value) : (string) $value;
        }

        return base64_encode(hash_hmac('sha512', $text, config('payway.api_key'), true));
    }

    private function common(PaywayPayment $payment): array
    {
        return ['req_time' => now('UTC')->format('YmdHis'), 'merchant_id' => config('payway.merchant_id'),
            'tran_id' => $payment->transaction_id, 'amount' => number_format((float) $payment->order->total, 2, '.', ''),
            'currency' => $payment->currency, 'lifetime' => config('payway.lifetime')];
    }

    private function qrFields(PaywayPayment $payment): array
    {
        $fields = $this->common($payment) + [
            'purchase_type' => 'purchase', 'payment_option' => 'abapay_khqr',
            'callback_url' => base64_encode(config('payway.callback_url')),
            'return_deeplink' => base64_encode(json_encode(['android_scheme' => self::RETURN_LINK, 'ios_scheme' => self::RETURN_LINK], JSON_UNESCAPED_SLASHES)),
            'qr_image_template' => config('payway.qr_template'),
        ];
        $fields['hash'] = $this->sign($fields, explode(' ', 'req_time merchant_id tran_id amount items first_name last_name email phone purchase_type payment_option callback_url return_deeplink currency custom_fields return_params payout lifetime qr_image_template credit_narration debit_narration'));

        return $fields;
    }

    public function hosted(PaywayPayment $payment): array
    {
        abort_if($payment->isTest() || $payment->isBakong(), 404);
        abort_unless($payment->status === 'pending' && $payment->expires_at->isFuture(), 410, 'This payment has expired or completed. Return to FarmYerng.');
        $fields = $this->common($payment) + [
            'type' => 'purchase',
            'payment_option' => match ($payment->order->payment_method) {
                'card' => 'cards', 'wechat' => 'wechat', 'alipay' => 'alipay', default => 'abapay_khqr',
            },
            'return_url' => base64_encode(config('payway.callback_url')),
            'view_type' => 'hosted_view', 'payment_gate' => '0',
        ];
        // The provider lifetime must never outlive the local stock reservation.
        $fields['lifetime'] = max(1, (int) ceil(now()->diffInSeconds($payment->expires_at) / 60));
        $fields['hash'] = $this->sign($fields, explode(' ', 'req_time merchant_id tran_id amount items shipping firstname lastname email phone type payment_option return_url cancel_url continue_success_url return_deeplink currency custom_fields return_params payout lifetime additional_params google_pay_token skip_success_page credit_narration debit_narration'));

        return ['action' => $this->baseUrl().'/api/payment-gateway/v1/payments/purchase', 'fields' => $fields];
    }

    private function post(string $endpoint, array $fields): array
    {
        try {
            $response = Http::acceptJson()->connectTimeout(5)->timeout(15)
                ->post($this->baseUrl().'/api/payment-gateway/v1/payments/'.$endpoint, $fields);
            if ($response->successful() && is_array($response->json())) {
                return $response->json();
            }
            $reason = 'HTTP '.$response->status();
        } catch (ConnectionException) {
            $reason = 'no connection or timed out';
        }
        // The reason only: never credentials, signed payloads or provider bodies.
        Log::warning('PayWay did not answer', ['endpoint' => $endpoint, 'reason' => $reason]);
        abort(503, $endpoint === 'generate-qr'
            ? 'ABA PayWay is not responding, so no QR was created and you were not charged. Try again later or choose cash on delivery.'
            : 'PayWay is temporarily unavailable. Please check payment status again.');
    }

    /**
     * An expired KHQR payment without a real QR: PayWay never gave us one, so
     * the customer had nothing to pay with. Hosted payments always ask PayWay.
     */
    private function neverShown(PaywayPayment $payment): bool
    {
        return ($payment->gateway_data === null || $payment->isTest())
            && in_array($payment->order->payment_method, self::QR_METHODS, true)
            && $payment->expires_at->copy()->addMinutes(2)->isPast();
    }

    /** Cancels a payment nobody could have paid, without asking PayWay, so an outage cannot hold stock. */
    private function giveUp(PaywayPayment $payment): PaywayPayment
    {
        return DB::transaction(function () use ($payment) {
            $payment = PaywayPayment::with('order.items')->lockForUpdate()->findOrFail($payment->id);
            // Checked again under the lock: a QR may have arrived meanwhile.
            if ($payment->status === 'pending' && ! $payment->stock_released && $this->neverShown($payment)) {
                $payment->verified_at = now();
                $this->release($payment, 'expired');
                $payment->save();
            }

            return $payment;
        });
    }

    /** Puts the stock back on sale and cancels the order. Call it with the payment locked, and save after. */
    private function release(PaywayPayment $payment, string $status): void
    {
        foreach ($payment->order->items->sortBy('product_id') as $item) {
            $product = Product::whereKey($item->product_id)->lockForUpdate()->first();
            if ($product && $product->stock_quantity !== null) {
                $changes = ['stock_quantity' => (float) $product->stock_quantity + (float) $item->quantity];
                if ((float) $product->stock_quantity === 0.0 && $product->availability === 'out_of_stock') {
                    $changes += ['availability' => 'available', 'is_available' => true];
                }
                $product->update($changes);
            }
        }
        // A callback repeated after cancellation must not restore stock twice.
        $payment->stock_released = true;
        $payment->status = $status;
        $payment->order->update(['status' => Order::CANCELLED, 'payment_status' => $status]);
    }

    public function verify(PaywayPayment $payment): PaywayPayment
    {
        if (in_array($payment->status, ['paid', 'review'], true)) {
            return $payment->load('order');
        }
        if ($this->neverShown($payment)) {
            return $this->giveUp($payment);
        }
        // PayWay has never heard of a sample payment.
        if ($payment->isTest()) {
            return $payment;
        }
        if ($payment->isBakong()) {
            $transaction = $this->bakong->transaction($payment);

            return $this->settle($payment,
                approved: $transaction !== null,
                matches: $transaction !== null && $this->bakong->matches($payment, $transaction),
                closed: $payment->expires_at->copy()->addMinutes(2)->isPast() ? 'expired' : null,
            );
        }
        $fields = ['req_time' => now('UTC')->format('YmdHis'), 'merchant_id' => config('payway.merchant_id'), 'tran_id' => $payment->transaction_id];
        $fields['hash'] = $this->sign($fields, ['req_time', 'merchant_id', 'tran_id']);
        $response = $this->post('check-transaction-2', $fields);
        $code = (string) data_get($response, 'status.code', '');
        $data = $response['data'] ?? [];
        // Status and totals come only from the authenticated server-to-server response.
        $approved = in_array($code, ['0', '00'], true) && ($data['payment_status'] ?? '') === 'APPROVED'
            && (string) ($data['payment_status_code'] ?? '') === '0';
        $expired = $payment->expires_at->copy()->addMinutes(2)->isPast();
        $terminal = in_array($code, ['0', '00'], true) && in_array($data['payment_status'] ?? '', ['DECLINED', 'CANCELLED'], true);
        $unpaidExpired = $expired && ($code === '6' || (in_array($code, ['0', '00'], true) && ($data['payment_status'] ?? '') === 'PENDING'));
        $matches = isset($data['original_amount'], $data['payment_amount'], $data['payment_currency'])
            && strtoupper($data['payment_currency']) === $payment->currency
            && number_format((float) $data['original_amount'], 2, '.', '') === $payment->order->total
            && number_format((float) $data['payment_amount'], 2, '.', '') === $payment->order->total
            && (float) ($data['refund_amount'] ?? 0) === 0.0;

        return $this->settle($payment, $approved, $matches, $terminal ? 'failed' : ($unpaidExpired ? 'expired' : null));
    }

    /**
     * Records what the provider said. $matches: the right amount reached the
     * right place. $closed: how an unpaid payment ended, or null to keep waiting.
     */
    private function settle(PaywayPayment $payment, bool $approved, bool $matches, ?string $closed): PaywayPayment
    {
        return DB::transaction(function () use ($payment, $approved, $matches, $closed) {
            $payment = PaywayPayment::with('order.items')->lockForUpdate()->findOrFail($payment->id);
            if (in_array($payment->status, ['paid', 'review'], true)) {
                return $payment;
            }
            $payment->verified_at = now();
            if ($approved) {
                $payment->status = $matches && ! $payment->stock_released ? 'paid' : 'review';
                $payment->order->update(['status' => $payment->status === 'paid' ? Order::PLACED : 'payment_review', 'payment_status' => $payment->status === 'paid' ? 'paid' : 'review']);
            } elseif ($closed !== null && ! $payment->stock_released) {
                $this->release($payment, $closed);
            }
            $payment->save();

            return $payment;
        });
    }
}
