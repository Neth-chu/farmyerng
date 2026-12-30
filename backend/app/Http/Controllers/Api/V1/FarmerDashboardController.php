<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\V1\FarmerDashboardResource;
use App\Services\FarmerDashboardService;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class FarmerDashboardController extends Controller
{
    /** The signed-in farmer's dashboard numbers. Customers get 403. */
    public function __invoke(Request $request, FarmerDashboardService $dashboard): FarmerDashboardResource
    {
        $farmer = $request->user()->farmer;
        abort_if($farmer === null, Response::HTTP_FORBIDDEN, 'This is not a farmer account.');

        return new FarmerDashboardResource($dashboard->summary($farmer));
    }
}
