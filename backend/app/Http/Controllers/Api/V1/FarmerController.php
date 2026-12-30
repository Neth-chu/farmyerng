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
            Farmer::orderByDesc('rating')->paginate(20)
        );
    }

    public function show(Farmer $farmer): FarmerResource
    {
        return new FarmerResource(
            $farmer->load(['products' => fn ($q) => $q->published()->available()->with(['category', 'farmer', 'photos'])])
        );
    }
}
