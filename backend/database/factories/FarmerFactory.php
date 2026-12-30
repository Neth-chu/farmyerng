<?php

namespace Database\Factories;

use App\Models\Farmer;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Farmer> */
class FarmerFactory extends Factory
{
    public function definition(): array
    {
        return [
            'name' => fake()->lastName().' Farm',
            'province' => fake()->randomElement(['Kandal', 'Battambang', 'Kampot', 'Kampong Speu']),
            'specialty' => fake()->words(2, true),
            'emoji' => '🧑‍🌾',
            'rating' => fake()->randomFloat(1, 3, 5),
        ];
    }
}
