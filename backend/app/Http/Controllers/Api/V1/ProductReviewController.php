<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\StoreReviewRequest;
use App\Http\Resources\V1\ReviewResource;
use App\Models\Product;
use App\Services\ReviewService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;

class ProductReviewController extends Controller
{
    public function __construct(private readonly ReviewService $reviews) {}

    /** GET /api/v1/products/{id}/reviews: newest first, 20 per page. */
    public function index(Product $product): AnonymousResourceCollection
    {
        abort_unless(Product::query()->published()->whereKey($product->id)->exists(), 404);

        return ReviewResource::collection($product->reviews()->with('user')->latest('id')->paginate(20));
    }

    /** POST /api/v1/products/{id}/reviews: add or replace the customer's own review. */
    public function store(StoreReviewRequest $request, Product $product): JsonResponse
    {
        $review = $this->reviews->save($request->user(), $product, $request->validated());

        return (new ReviewResource($review->load('user')))
            ->response()
            ->setStatusCode($review->wasRecentlyCreated ? Response::HTTP_CREATED : Response::HTTP_OK);
    }
}
