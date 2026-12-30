<?php

namespace Database\Seeders;

use App\Models\Category;
use App\Models\Farmer;
use App\Models\Product;
use Illuminate\Database\Seeder;

/** Sample catalogue matching the Flutter app's home screen. */
class CatalogSeeder extends Seeder
{
    public function run(): void
    {
        $categories = collect([
            ['slug' => 'vegetables', 'name' => 'Vegetables', 'emoji' => '🥬'],
            ['slug' => 'fruits', 'name' => 'Fruits', 'emoji' => '🥭'],
            ['slug' => 'rice', 'name' => 'Rice', 'emoji' => '🌾'],
            ['slug' => 'herbs', 'name' => 'Herbs', 'emoji' => '🌿'],
            ['slug' => 'roots', 'name' => 'Roots', 'emoji' => '🥔'],
        ])->mapWithKeys(fn (array $c, int $i) => [
            $c['slug'] => Category::updateOrCreate(['slug' => $c['slug']], $c + ['sort_order' => $i + 1]),
        ]);

        $farmers = collect([
            ['name' => 'Sokha Farm', 'province' => 'Kandal', 'rating' => 4.9, 'specialty' => 'Mangoes & herbs', 'emoji' => '👩‍🌾'],
            ['name' => 'Battambang Co-op', 'province' => 'Battambang', 'rating' => 4.8, 'specialty' => 'Jasmine rice', 'emoji' => '👨‍🌾'],
            ['name' => 'Green Valley', 'province' => 'Kampong Speu', 'rating' => 4.7, 'specialty' => 'Leafy greens', 'emoji' => '🧑‍🌾'],
            ['name' => 'Dara Garden', 'province' => 'Takeo', 'rating' => 4.6, 'specialty' => 'Chilies & peppers', 'emoji' => '🧑‍🌾'],
            ['name' => 'Kampot Fields', 'province' => 'Kampot', 'rating' => 4.6, 'specialty' => 'Root vegetables', 'emoji' => '👨‍🌾'],
        ])->mapWithKeys(fn (array $f) => [
            $f['name'] => Farmer::updateOrCreate(['name' => $f['name']], $f),
        ]);

        $products = [
            ['Sweet mango', '🥭', '#FFF1CC', 1.5, 'kg', 'Sokha Farm', 'fruits'],
            ['Bok choy', '🥬', '#E3F3DC', 0.8, 'bunch', 'Green Valley', 'vegetables'],
            ['Jasmine rice', '🌾', '#F6EBCF', 1.2, 'kg', 'Battambang Co-op', 'rice'],
            ['Red chili', '🌶️', '#FDE2DC', 0.5, '100 g', 'Dara Garden', 'vegetables'],
            ['Lemongrass', '🌿', '#E6F2D9', 0.3, 'bunch', 'Sokha Farm', 'herbs'],
            ['Sweet potato', '🍠', '#F7E1D3', 0.9, 'kg', 'Kampot Fields', 'roots'],
        ];

        foreach ($products as [$name, $emoji, $tint, $price, $unit, $farm, $category]) {
            Product::updateOrCreate(
                ['name' => $name, 'farmer_id' => $farmers[$farm]->id],
                [
                    'category_id' => $categories[$category]->id,
                    'emoji' => $emoji,
                    'tint' => $tint,
                    'price' => $price,
                    'unit' => $unit,
                ],
            );
        }
    }
}
