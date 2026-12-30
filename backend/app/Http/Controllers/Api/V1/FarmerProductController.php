<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\EditFarmerProductRequest;
use App\Http\Requests\Api\V1\StoreFarmerProductRequest;
use App\Http\Requests\Api\V1\UpdateFarmerProductRequest;
use App\Http\Resources\V1\FarmerProductResource;
use App\Models\Farmer;
use App\Services\FarmerProductService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;

class FarmerProductController extends Controller
{
    public function __construct(private readonly FarmerProductService $products) {}

    /** GET /api/v1/farmer/products: every listing of this farm, newest first. */
    public function index(Request $request): AnonymousResourceCollection
    {
        $products = $this->farmer($request)->products()
            ->with(['category', 'photos'])
            ->latest('id')
            ->limit(500)
            ->get();

        return FarmerProductResource::collection($products);
    }

    /** PATCH /api/v1/farmer/products/{id}: publish, pause, price or stock. */
    public function update(UpdateFarmerProductRequest $request, int $product): FarmerProductResource
    {
        $listing = $this->farmer($request)->products()->findOrFail($product);

        return new FarmerProductResource($this->products->update($listing, $request->validated()));
    }

    /** POST /api/v1/farmer/products/{id} (multipart): the "Edit product" form. */
    public function edit(EditFarmerProductRequest $request): FarmerProductResource
    {
        return new FarmerProductResource($this->products->edit(
            $request->listing(),
            $request->safe()->except(['photos', 'remove_photos']),
            $request->file('photos', []),
            array_map('intval', $request->validated('remove_photos', [])),
        ));
    }

    /** DELETE /api/v1/farmer/products/{id} */
    public function destroy(Request $request, int $product): Response
    {
        $this->products->delete($this->farmer($request)->products()->findOrFail($product));

        return response()->noContent();
    }

    /** POST /api/v1/farmer/products (multipart): publish, schedule or save a draft. */
    public function store(StoreFarmerProductRequest $request): JsonResponse
    {
        $product = $this->products->create(
            $this->farmer($request),
            $request->safe()->except('photos'),
            $request->file('photos', []),
        );

        return (new FarmerProductResource($product))->response()->setStatusCode(Response::HTTP_CREATED);
    }

    private function farmer(Request $request): Farmer
    {
        $farmer = $request->user()->farmer;
        abort_if($farmer === null, Response::HTTP_FORBIDDEN, 'This is not a farmer account.');

        return $farmer;
    }
}
