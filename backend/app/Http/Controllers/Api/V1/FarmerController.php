<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\V1\FarmerResource;
use App\Models\Farmer;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class FarmerController extends Controller
{
    public function index(): AnonymousResourceCollection
    {
        return FarmerResource::collection(
            Farmer::query()->real()->selling()->orderByDesc('rating')->latest('id')->paginate(20)
        );
    }

    public function show(Farmer $farmer): FarmerResource
    {
        abort_unless(Farmer::query()->real()->whereKey($farmer->id)->exists(), 404);

        return new FarmerResource(
            $farmer->load(['products' => fn ($q) => $q->published()->available()->with(['category', 'farmer', 'photos'])])
        );
    }
}
