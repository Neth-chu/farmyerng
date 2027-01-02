<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\ProductIndexRequest;
use App\Http\Resources\V1\ProductDetailResource;
use App\Http\Resources\V1\ProductResource;
use App\Models\Product;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class ProductController extends Controller
{
    /** GET /api/v1/products?category=fruits&search=mango&sort=popular */
    public function index(ProductIndexRequest $request): AnonymousResourceCollection
    {
        $products = Product::query()
            ->with(['category', 'farmer', 'photos'])
            ->published()
            ->available()
            ->inCategory($request->validated('category'))
            ->search($request->validated('search'))
            ->when($request->validated('sort') === 'popular', fn ($q) => $q->popular())
            ->latest('id')
            ->paginate($request->integer('per_page', 20))
            ->withQueryString();

        return ProductResource::collection($products);
    }

    /** GET /api/v1/products/{id}: everything for the product detail screen. */
    public function show(Product $product): ProductDetailResource
    {
        abort_unless(Product::query()->published()->whereKey($product->id)->exists(), 404);

        $product
            ->load(['category', 'farmer', 'photos', 'reviews' => fn ($q) => $q->with('user')->latest('id')->limit(20)])
            ->loadCount('reviews')
            ->loadAvg('reviews', 'rating');

        return new ProductDetailResource($product);
    }
}
