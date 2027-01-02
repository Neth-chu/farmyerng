<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\PaywayCallbackRequest;
use App\Http\Requests\Api\V1\StartPaywayRequest;
use App\Http\Resources\V1\PaywayPaymentResource;
use App\Models\PaywayPayment;
use App\Services\PaywayService;
use Illuminate\Http\Request;

class PaywayController extends Controller
{
    public function __construct(private readonly PaywayService $payway) {}

    public function methods()
    {
        return response()->json(['data' => ['methods' => $this->payway->methods()]]);
    }

    public function store(StartPaywayRequest $request)
    {
        return (new PaywayPaymentResource($this->payway->start($request->user(), $request->validated())))->response()->setStatusCode(201);
    }

    public function show(Request $request, int $payment)
    {
        $payment = PaywayPayment::where('user_id', $request->user()->id)->findOrFail($payment);

        return new PaywayPaymentResource($this->payway->verify($payment));
    }

    /** Local test mode only. */
    public function payTest(Request $request, int $payment)
    {
        $payment = PaywayPayment::where('user_id', $request->user()->id)->findOrFail($payment);

        return new PaywayPaymentResource($this->payway->payTest($payment));
    }

    public function callback(PaywayCallbackRequest $request)
    {
        $payment = PaywayPayment::where('transaction_id', $request->validated('tran_id'))->first();
        if ($payment) {
            $this->payway->verify($payment);
        }

        // Callback claims (amount/status) are never trusted.
        return response()->json(['received' => true]);
    }

    public function checkout(PaywayPayment $payment)
    {
        $hosted = $this->payway->hosted($payment);

        return response()->view('payments.payway', $hosted)
            ->header('Cache-Control', 'no-store, private')
            ->header('Referrer-Policy', 'no-referrer')
            ->header('X-Frame-Options', 'DENY');
    }
}
