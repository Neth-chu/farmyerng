<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\StoreOrderRequest;
use App\Http\Resources\V1\OrderResource;
use App\Services\OrderService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;

class OrderController extends Controller
{
    public function __construct(private readonly OrderService $orders) {}

    /** GET /api/v1/orders: the customer's latest orders, newest first. */
    public function index(Request $request): AnonymousResourceCollection
    {
        $orders = $request->user()->orders()->where('status', '!=', 'awaiting_payment')->withDetails()->latest('id')->limit(100)->get();

        return OrderResource::collection($orders);
    }

    /** GET /api/v1/orders/{id}: one of the customer's own orders. */
    public function show(Request $request, int $order): OrderResource
    {
        return new OrderResource($request->user()->orders()->withDetails()->findOrFail($order));
    }

    /** POST /api/v1/orders: place an order from the cart at checkout. */
    public function store(StoreOrderRequest $request): JsonResponse
    {
        $order = $this->orders->place($request->user(), $request->validated());
        $order->load(['items.farmer', 'items.product']);

        return (new OrderResource($order))->response()->setStatusCode(Response::HTTP_CREATED);
    }
}
