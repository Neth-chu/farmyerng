<?php

namespace Database\Factories;

use App\Models\Category;
use App\Models\Farmer;
use App\Models\Product;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Product> */
class ProductFactory extends Factory
{
    public function definition(): array
    {
        return [
            'farmer_id' => Farmer::factory(),
            'category_id' => Category::factory(),
            'name' => fake()->words(2, true),
            'emoji' => '🥬',
            'tint' => '#E3F3DC',
            'price' => fake()->randomFloat(2, 0.2, 10),
            'unit' => fake()->randomElement(['kg', 'bunch', '100 g']),
            'is_available' => true,
        ];
    }

    public function unavailable(): static
    {
        return $this->state(['is_available' => false]);
    }
}
