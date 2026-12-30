<?php

namespace Tests\Unit;

use App\Models\Product;
use PHPUnit\Framework\TestCase;

class ProductPriceTest extends TestCase
{
    public function test_price_is_cast_to_two_decimals(): void
    {
        $product = new Product(['price' => 1.5]);

        $this->assertSame('1.50', $product->price);
    }
}
