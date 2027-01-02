<?php

namespace App\Services;

use App\Models\PaywayPayment;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use KHQR\BakongKHQR;
use KHQR\Helpers\KHQRData;
use KHQR\Models\MerchantInfo;

/** Bakong KHQR without PayWay: the QR is made here, and Bakong says whether it was paid. */
class BakongService
{
    private const HOSTS = ['https://api-bakong.nbc.gov.kh/v1', 'https://sit-api-bakong.nbc.gov.kh/v1'];

    /** Without a working token a payment could never be confirmed, so no QR is offered either. */
    public function enabled(): bool
    {
        foreach (['account_id', 'merchant_id', 'merchant_name', 'merchant_city', 'token'] as $key) {
            if (trim((string) config("bakong.{$key}")) === '') {
                return false;
            }
        }

        return in_array($this->baseUrl(), self::HOSTS, true) && ! $this->tokenExpired();
    }

    private function baseUrl(): string
    {
        return rtrim((string) config('bakong.base_url'), '/');
    }

    /** Open API tokens are JWTs that last 90 days. */
    private function tokenExpired(): bool
    {
        $claims = json_decode((string) base64_decode(strtr(explode('.', (string) config('bakong.token'))[1] ?? '', '-_', '+/')), true);

        return is_numeric($claims['exp'] ?? null) && (int) $claims['exp'] <= now()->getTimestamp();
    }

    /** What to keep on the payment: the QR, and what is needed to check it later. */
    public function qr(PaywayPayment $payment): array
    {
        $account = trim((string) config('bakong.account_id'));
        $result = BakongKHQR::generateMerchant(new MerchantInfo(
            bakongAccountID: $account,
            merchantName: (string) config('bakong.merchant_name'),
            merchantCity: (string) config('bakong.merchant_city'),
            merchantID: trim((string) config('bakong.merchant_id')),
            acquiringBank: (string) config('bakong.acquiring_bank'),
            currency: KHQRData::CURRENCY_USD,
            amount: (float) $payment->order->total,
            billNumber: $payment->transaction_id,
            storeLabel: 'FarmYerng',
            terminalLabel: 'APP',
            expirationTimestamp: (string) $payment->expires_at->getTimestampMs(),
            merchantCategoryCode: (string) config('bakong.merchant_category'),
        ));

        return [
            'provider' => 'bakong',
            'qrString' => $result->data['qr'],
            'md5' => $result->data['md5'],
            'account' => $account,
            'merchant' => (string) config('bakong.merchant_name'),
        ];
    }

    /**
     * The transfer that paid this QR, or null when Bakong has none. Any other
     * answer is an error, so an outage is never mistaken for "not paid".
     */
    public function transaction(PaywayPayment $payment): ?array
    {
        try {
            $response = Http::acceptJson()->withToken((string) config('bakong.token'))->connectTimeout(5)->timeout(15)
                ->post($this->baseUrl().'/check_transaction_by_md5', ['md5' => $payment->gateway_data['md5']]);
            $code = $response->json('responseCode');
            if ($response->successful() && $code === 0 && is_array($response->json('data'))) {
                return $response->json('data');
            }
            // 1: no such transaction yet. 3: the transfer failed.
            if ($response->status() < 500 && $code === 1 && in_array($response->json('errorCode'), [1, 3], true)) {
                return null;
            }
            $reason = 'HTTP '.$response->status().', error '.json_encode($response->json('errorCode'));
        } catch (ConnectionException) {
            $reason = 'no connection or timed out';
        }
        // The reason only: never the token, the QR or who paid.
        Log::warning('Bakong did not answer', ['payment' => $payment->id, 'reason' => $reason]);
        abort(503, 'Bakong could not confirm the payment right now. If you already paid, do not pay again; we will keep checking.');
    }

    /** Exactly this amount, in this currency, to the account in the QR. */
    public function matches(PaywayPayment $payment, array $transaction): bool
    {
        return strtoupper((string) ($transaction['currency'] ?? '')) === $payment->currency
            && number_format((float) ($transaction['amount'] ?? 0), 2, '.', '') === $payment->order->total
            && strcasecmp(trim((string) ($transaction['toAccountId'] ?? '')), $payment->gateway_data['account']) === 0;
    }
}
