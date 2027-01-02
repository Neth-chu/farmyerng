<?php

namespace App\Services;

use App\Models\Category;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\ProductPhoto;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;
use Throwable;

class FarmerProductService
{
    /** Fields copied straight from the validated form. */
    private const FIELDS = [
        'name', 'description', 'variety', 'province', 'district', 'commune', 'village',
        'price', 'unit', 'min_order', 'wholesale_price', 'bulk_discount',
        'stock_quantity', 'stock_unit', 'low_stock_alert', 'harvested_on', 'next_harvest_on',
        'production_method', 'quality_grade', 'delivery_areas', 'delivery_fee', 'delivery_time',
        'pickup_location', 'contact_phone',
    ];

    /**
     * Creates the listing and stores its photos in order (the first is the
     * main photo). Nothing is kept if a photo cannot be saved.
     *
     * @param  array<string, mixed>  $data  validated StoreFarmerProductRequest input
     * @param  list<UploadedFile>  $photos
     */
    public function create(Farmer $farmer, array $data, array $photos): Product
    {
        $category = isset($data['category']) ? Category::query()->where('slug', $data['category'])->first() : null;
        $availability = $data['availability'] ?? 'available';
        $status = $data['status'];
        $stored = [];

        try {
            return DB::transaction(function () use ($farmer, $data, $photos, $category, $availability, $status, &$stored) {
                $product = $farmer->products()->create([
                    ...array_intersect_key($data, array_flip(self::FIELDS)),
                    'category_id' => $category?->id,
                    'emoji' => $category?->emoji,
                    'availability' => $availability,
                    'is_available' => $availability !== 'out_of_stock',
                    'is_organic' => $this->flag($data, 'is_organic'),
                    'chemical_free' => $this->flag($data, 'chemical_free'),
                    'farm_pickup' => $this->flag($data, 'farm_pickup') ?? true,
                    'delivery' => $this->flag($data, 'delivery') ?? true,
                    'status' => $status,
                    'publish_at' => $status === Product::SCHEDULED ? $data['publish_at'] : null,
                ]);

                foreach (array_values($photos) as $position => $photo) {
                    $path = $photo->store("products/{$product->id}", ProductPhoto::disk());
                    if ($path === false) {
                        throw new \RuntimeException('Could not save a product photo.');
                    }
                    $stored[] = $path;
                    $product->photos()->create(['path' => $path, 'position' => $position]);
                }

                return $product->load(['category', 'photos']);
            });
        } catch (Throwable $e) {
            Storage::disk(ProductPhoto::disk())->delete($stored);
            throw $e;
        }
    }

    /**
     * Applies quick changes. Publishing needs a complete listing; stock at 0
     * marks the product out of stock, and new stock makes it available again.
     *
     * @param  array{status?: string, price?: numeric, stock_quantity?: numeric, availability?: string}  $changes
     *
     * @throws ValidationException
     */
    public function update(Product $product, array $changes): Product
    {
        if (($changes['status'] ?? null) === Product::PUBLISHED) {
            $missing = $this->missingForPublishing($product, $changes);
            if ($missing !== []) {
                throw ValidationException::withMessages([
                    'status' => 'Add '.$this->listWords($missing).' before publishing.',
                ]);
            }
            $changes['publish_at'] = null;
        }

        if (array_key_exists('stock_quantity', $changes) && ! isset($changes['availability'])) {
            if ((float) $changes['stock_quantity'] <= 0) {
                $changes['availability'] = 'out_of_stock';
            } elseif ($product->availability === 'out_of_stock') {
                $changes['availability'] = 'available';
            }
        }
        if (isset($changes['availability'])) {
            $changes['is_available'] = $changes['availability'] !== 'out_of_stock';
        }

        $product->update($changes);

        return $product->load(['category', 'photos']);
    }

    /**
     * Saves the "Edit product" form: only the fields given change. Photos in
     * $removeIds are deleted, new ones go after those kept, and positions
     * are renumbered so the first is the main photo.
     *
     * @param  array<string, mixed>  $data  validated EditFarmerProductRequest input
     * @param  list<UploadedFile>  $photos
     * @param  list<int>  $removeIds
     */
    public function edit(Product $product, array $data, array $photos, array $removeIds): Product
    {
        $changes = array_intersect_key($data, array_flip(self::FIELDS));
        if (array_key_exists('category', $data)) {
            $category = $data['category'] === null ? null : Category::query()->where('slug', $data['category'])->first();
            $changes['category_id'] = $category?->id;
            $changes['emoji'] = $category?->emoji;
        }
        foreach (['is_organic', 'chemical_free', 'farm_pickup', 'delivery'] as $flag) {
            if (array_key_exists($flag, $data)) {
                $changes[$flag] = $this->flag($data, $flag) ?? in_array($flag, ['farm_pickup', 'delivery'], true);
            }
        }
        if (array_key_exists('availability', $data) && $data['availability'] !== null) {
            $changes['availability'] = $data['availability'];
        } elseif (array_key_exists('stock_quantity', $data) && $data['stock_quantity'] !== null) {
            if ((float) $data['stock_quantity'] <= 0) {
                $changes['availability'] = 'out_of_stock';
            } elseif ($product->availability === 'out_of_stock') {
                $changes['availability'] = 'available';
            }
        }
        if (isset($changes['availability'])) {
            $changes['is_available'] = $changes['availability'] !== 'out_of_stock';
        }

        $stored = [];
        $removed = [];
        try {
            DB::transaction(function () use ($product, $changes, $photos, $removeIds, &$stored, &$removed) {
                $product->update($changes);

                $gone = $product->photos()->whereIn('id', $removeIds)->get();
                $removed = $gone->pluck('path')->all();
                $product->photos()->whereIn('id', $gone->pluck('id'))->delete();

                $position = $product->photos()->max('position') ?? -1;
                foreach (array_values($photos) as $photo) {
                    $path = $photo->store("products/{$product->id}", ProductPhoto::disk());
                    if ($path === false) {
                        throw new \RuntimeException('Could not save a product photo.');
                    }
                    $stored[] = $path;
                    $product->photos()->create(['path' => $path, 'position' => ++$position]);
                }

                foreach ($product->photos()->get() as $index => $kept) {
                    if ($kept->position !== $index) {
                        $kept->update(['position' => $index]);
                    }
                }
            });
        } catch (Throwable $e) {
            Storage::disk(ProductPhoto::disk())->delete($stored);
            throw $e;
        }
        Storage::disk(ProductPhoto::disk())->delete($removed);

        return $product->refresh()->load(['category', 'photos']);
    }

    /** Deletes the listing and its photo files. */
    public function delete(Product $product): void
    {
        $paths = $product->photos()->pluck('path')->all();
        $product->delete();
        Storage::disk(ProductPhoto::disk())->delete($paths);
    }

    /** @return list<string> */
    private function missingForPublishing(Product $product, array $changes): array
    {
        $missing = [];
        if ($product->category_id === null) {
            $missing[] = 'a category';
        }
        if (($changes['price'] ?? $product->price) === null || $product->unit === null) {
            $missing[] = 'a price';
        }
        if (($changes['stock_quantity'] ?? $product->stock_quantity) === null || $product->stock_unit === null) {
            $missing[] = 'stock';
        }
        if (! $product->photos()->exists()) {
            $missing[] = 'a photo';
        }

        return $missing;
    }

    /** ["a", "b", "c"] → "a, b and c" */
    private function listWords(array $words): string
    {
        $last = array_pop($words);

        return $words === [] ? $last : implode(', ', $words).' and '.$last;
    }

    /** "1"/"0"/true/false from multipart, or null when not sent. */
    private function flag(array $data, string $key): ?bool
    {
        if (! array_key_exists($key, $data) || $data[$key] === null) {
            return null;
        }

        return filter_var($data[$key], FILTER_VALIDATE_BOOLEAN);
    }
}
