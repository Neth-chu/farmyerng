<?php

namespace App\Http\Requests\Api\V1;

use App\Models\Product;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

/**
 * The farmer "Edit product" form, sent as multipart/form-data. Only the
 * fields sent are changed. New `photos[]` go after the photos kept, and
 * `remove_photos[]` names existing photos (by id) to delete. A listing
 * that is not a draft must keep the fields marked * and at least one photo.
 */
class EditFarmerProductRequest extends FormRequest
{
    private ?Product $listing = null;

    /** Only farmers edit listings (other accounts get 403). */
    public function authorize(): bool
    {
        return $this->user()?->farmer !== null;
    }

    /** The listing being edited: one of this farm's products, or 404. */
    public function listing(): Product
    {
        return $this->listing ??= $this->user()->farmer->products()->findOrFail((int) $this->route('product'));
    }

    protected function prepareForValidation(): void
    {
        if (is_string($this->input('contact_phone'))) {
            $this->merge(['contact_phone' => preg_replace('/[\s\-().]/', '', $this->input('contact_phone')) ?: null]);
        }
    }

    public function rules(): array
    {
        $required = $this->listing()->status === Product::DRAFT ? 'nullable' : 'required';

        return [
            'name' => ['sometimes', 'required', 'string', 'min:2', 'max:120'],
            'category' => ['sometimes', $required, 'string', Rule::exists('categories', 'slug')],
            'description' => ['sometimes', 'nullable', 'string', 'max:2000'],
            'variety' => ['sometimes', 'nullable', 'string', 'max:120'],
            'province' => ['sometimes', 'nullable', 'string', 'max:80'],
            'district' => ['sometimes', 'nullable', 'string', 'max:80'],
            'commune' => ['sometimes', 'nullable', 'string', 'max:80'],
            'village' => ['sometimes', 'nullable', 'string', 'max:80'],

            'photos' => ['sometimes', 'array', 'max:'.Product::MAX_PHOTOS],
            'photos.*' => ['image', 'mimes:jpg,jpeg,png,webp', 'max:8192'],
            'remove_photos' => ['sometimes', 'array'],
            'remove_photos.*' => ['integer'],

            'price' => ['sometimes', $required, 'numeric', 'min:0.01', 'max:99999'],
            'unit' => ['sometimes', $required, Rule::in(Product::UNITS)],
            'min_order' => ['sometimes', 'nullable', 'numeric', 'min:0', 'max:99999'],
            'wholesale_price' => ['sometimes', 'nullable', 'numeric', 'min:0.01', 'max:99999'],
            'bulk_discount' => ['sometimes', 'nullable', 'integer', 'min:0', 'max:90'],

            'stock_quantity' => ['sometimes', $required, 'numeric', 'min:0', 'max:9999999'],
            'stock_unit' => ['sometimes', $required, Rule::in(Product::UNITS)],
            'low_stock_alert' => ['sometimes', 'nullable', 'numeric', 'min:0', 'max:9999999'],
            'harvested_on' => ['sometimes', 'nullable', 'date'],
            'next_harvest_on' => ['sometimes', 'nullable', 'date'],
            'availability' => ['sometimes', 'nullable', Rule::in(Product::AVAILABILITY)],

            'is_organic' => ['sometimes', 'nullable', 'boolean'],
            'chemical_free' => ['sometimes', 'nullable', 'boolean'],
            'production_method' => ['sometimes', 'nullable', Rule::in(Product::PRODUCTION_METHODS)],
            'quality_grade' => ['sometimes', 'nullable', Rule::in(Product::QUALITY_GRADES)],

            'farm_pickup' => ['sometimes', 'nullable', 'boolean'],
            'delivery' => ['sometimes', 'nullable', 'boolean'],
            'delivery_areas' => ['sometimes', 'nullable', 'array', 'max:30'],
            'delivery_areas.*' => ['string', 'max:80'],
            'delivery_fee' => ['sometimes', 'nullable', 'numeric', 'min:0', 'max:9999'],
            'delivery_time' => ['sometimes', 'nullable', 'string', 'max:40'],
            'pickup_location' => ['sometimes', 'nullable', 'string', 'max:160'],
            'contact_phone' => ['sometimes', 'nullable', 'string', 'regex:/^\+[1-9]\d{7,14}$/'],
        ];
    }

    /** Photo count after the edit, and harvest dates in order. */
    public function after(): array
    {
        return [function (Validator $validator) {
            $listing = $this->listing();
            if ($validator->errors()->isNotEmpty()) {
                return;
            }

            $remove = array_map('intval', (array) $this->input('remove_photos', []));
            $kept = $listing->photos()->whereNotIn('id', $remove)->count();
            $total = $kept + count($this->file('photos', []));
            if ($total > Product::MAX_PHOTOS) {
                $validator->errors()->add('photos', 'You can add up to '.Product::MAX_PHOTOS.' photos.');
            } elseif ($total === 0 && $listing->status !== Product::DRAFT) {
                $validator->errors()->add('photos', 'Add at least 1 photo of your product.');
            }

            $harvested = $this->has('harvested_on') ? $this->input('harvested_on') : $listing->harvested_on?->toDateString();
            $next = $this->has('next_harvest_on') ? $this->input('next_harvest_on') : $listing->next_harvest_on?->toDateString();
            if ($harvested && $next && strtotime($next) < strtotime($harvested)) {
                $validator->errors()->add('next_harvest_on', 'The next harvest must be after the harvest date.');
            }
        }];
    }

    public function messages(): array
    {
        return [
            'name.required' => 'Enter the product name.',
            'photos.max' => 'You can add up to '.Product::MAX_PHOTOS.' photos.',
            'photos.*.image' => 'Each photo must be a picture (JPG, PNG or WebP).',
            'photos.*.mimes' => 'Each photo must be a picture (JPG, PNG or WebP).',
            'photos.*.max' => 'Each photo must be smaller than 8 MB.',
            'category.required' => 'Choose a category.',
            'price.required' => 'Enter a selling price.',
            'unit.required' => 'Choose a unit.',
            'stock_quantity.required' => 'Enter the available quantity.',
            'stock_unit.required' => 'Choose a stock unit.',
            'contact_phone.regex' => 'Enter a valid phone number.',
        ];
    }
}
