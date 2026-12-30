<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\AdminCategoryRequest;
use App\Http\Requests\Api\V1\AdminProductRequest;
use App\Http\Resources\V1\AdminProductResource;
use App\Http\Resources\V1\CategoryResource;
use App\Models\Category;
use App\Models\Product;
use App\Services\FarmerProductService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class AdminCatalogController extends Controller
{
    public function products(): AnonymousResourceCollection
    {
        return AdminProductResource::collection(
            Product::with(['category', 'farmer', 'photos'])->latest('id')->paginate(30)
        );
    }

    public function updateProduct(AdminProductRequest $request, Product $product, FarmerProductService $service): AdminProductResource
    {
        return new AdminProductResource(
            $service->edit($product, $request->validated(), [], [])->load('farmer')
        );
    }

    public function storeCategory(AdminCategoryRequest $request): JsonResponse
    {
        return (new CategoryResource(Category::create($request->validated())))->response()->setStatusCode(201);
    }

    public function updateCategory(AdminCategoryRequest $request, Category $category): CategoryResource
    {
        $category->update($request->validated());

        return new CategoryResource($category);
    }
}
