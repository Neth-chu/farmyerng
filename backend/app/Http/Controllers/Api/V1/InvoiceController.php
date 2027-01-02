<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\V1\InvoiceResource;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class InvoiceController extends Controller
{
    /** GET /api/v1/invoices: the customer's payments, also those not finished, newest first. */
    public function index(Request $request): AnonymousResourceCollection
    {
        return InvoiceResource::collection(
            $request->user()->orders()->withInvoiceDetails()->latest('id')->limit(500)->get()
        );
    }

    /** GET /api/v1/invoices/{order}: one of the customer's own orders. */
    public function show(Request $request, int $order): InvoiceResource
    {
        return new InvoiceResource($request->user()->orders()->withInvoiceDetails()->findOrFail($order));
    }
}
