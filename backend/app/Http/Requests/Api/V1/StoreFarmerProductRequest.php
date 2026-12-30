<?php

namespace App\Http\Requests\Api\V1;

use App\Models\Product;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * The farmer "Upload product" form, sent as multipart/form-data.
 * Drafts need only a name; published and scheduled listings need the
 * fields marked * in the app and at least one photo.
 */
class StoreFarmerProductRequest extends FormRequest
{
    protected function prepareForValidation(): void
    {
        if (is_string($this->input('contact_phone'))) {
            $this->merge(['contact_phone' => preg_replace('/[\s\-().]/', '', $this->input('contact_phone')) ?: null]);
        }
    }

    public function rules(): array
    {
        $listing = Rule::requiredIf(fn () => $this->input('status') !== Product::DRAFT);

        return [
            'status' => ['required', Rule::in(Product::STATUSES)],
            'publish_at' => ['nullable', 'required_if:status,'.Product::SCHEDULED, 'date', 'after:now'],

            'name' => ['required', 'string', 'min:2', 'max:120'],
            'category' => [$listing, 'nullable', 'string', Rule::exists('categories', 'slug')],
            'description' => ['nullable', 'string', 'max:2000'],
            'variety' => ['nullable', 'string', 'max:120'],
            'province' => ['nullable', 'string', 'max:80'],
            'district' => ['nullable', 'string', 'max:80'],
            'commune' => ['nullable', 'string', 'max:80'],
            'village' => ['nullable', 'string', 'max:80'],

            'photos' => [$listing, 'array', 'max:'.Product::MAX_PHOTOS],
            'photos.*' => ['image', 'mimes:jpg,jpeg,png,webp', 'max:8192'],

            'price' => [$listing, 'nullable', 'numeric', 'min:0.01', 'max:99999'],
            'unit' => [$listing, 'nullable', Rule::in(Product::UNITS)],
            'min_order' => ['nullable', 'numeric', 'min:0', 'max:99999'],
            'wholesale_price' => ['nullable', 'numeric', 'min:0.01', 'max:99999'],
            'bulk_discount' => ['nullable', 'integer', 'min:0', 'max:90'],

            'stock_quantity' => [$listing, 'nullable', 'numeric', 'min:0', 'max:9999999'],
            'stock_unit' => [$listing, 'nullable', Rule::in(Product::UNITS)],
            'low_stock_alert' => ['nullable', 'numeric', 'min:0', 'max:9999999'],
            'harvested_on' => ['nullable', 'date'],
            'next_harvest_on' => ['nullable', 'date', 'after_or_equal:harvested_on'],
            'availability' => ['nullable', Rule::in(Product::AVAILABILITY)],

            'is_organic' => ['nullable', 'boolean'],
            'chemical_free' => ['nullable', 'boolean'],
            'production_method' => ['nullable', Rule::in(Product::PRODUCTION_METHODS)],
            'quality_grade' => ['nullable', Rule::in(Product::QUALITY_GRADES)],

            'farm_pickup' => ['nullable', 'boolean'],
            'delivery' => ['nullable', 'boolean'],
            'delivery_areas' => ['nullable', 'array', 'max:30'],
            'delivery_areas.*' => ['string', 'max:80'],
            'delivery_fee' => ['nullable', 'numeric', 'min:0', 'max:9999'],
            'delivery_time' => ['nullable', 'string', 'max:40'],
            'pickup_location' => ['nullable', 'string', 'max:160'],
            'contact_phone' => ['nullable', 'string', 'regex:/^\+[1-9]\d{7,14}$/'],
        ];
    }

    public function messages(): array
    {
        return [
            'photos.required' => 'Add at least 1 photo of your product.',
            'photos.max' => 'You can add up to '.Product::MAX_PHOTOS.' photos.',
            'photos.*.image' => 'Each photo must be a picture (JPG, PNG or WebP).',
            'photos.*.mimes' => 'Each photo must be a picture (JPG, PNG or WebP).',
            'photos.*.max' => 'Each photo must be smaller than 8 MB.',
            'category.required' => 'Choose a category.',
            'price.required' => 'Enter a selling price.',
            'unit.required' => 'Choose a unit.',
            'stock_quantity.required' => 'Enter the available quantity.',
            'stock_unit.required' => 'Choose a stock unit.',
            'publish_at.required_if' => 'Choose when to publish.',
            'publish_at.after' => 'Choose a time in the future.',
            'next_harvest_on.after_or_equal' => 'The next harvest must be after the harvest date.',
            'contact_phone.regex' => 'Enter a valid phone number.',
        ];
    }
}
