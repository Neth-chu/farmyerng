<?php

namespace Tests\Feature\Api\V1;

use App\Models\Farmer;
use App\Models\Order;
use App\Models\Product;
use App\Models\Review;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class ProductReviewTest extends TestCase
{
    use RefreshDatabase;

    private Product $product;

    protected function setUp(): void
    {
        parent::setUp();
        $this->product = Product::factory()->create(['status' => Product::PUBLISHED]);
    }

    private function order(User $user, Product $product, string $status = Order::DELIVERED): void
    {
        $order = $user->orders()->create([
            'number' => 'ORD-'.fake()->unique()->numerify('########'),
            'status' => $status,
            'payment_method' => 'cash',
            'address_label' => 'Home',
            'address_line' => 'Street 271, Phnom Penh',
            'phone' => '+85512345678',
            'delivery_on' => '2026-12-27',
            'delivery_window' => Order::WINDOWS['today'],
            'subtotal' => 1, 'delivery_fee' => 0, 'total' => 1,
        ]);
        $order->items()->create([
            'product_id' => $product->id, 'farmer_id' => $product->farmer_id, 'name' => $product->name,
            'unit' => 'kg', 'unit_price' => 1, 'quantity' => 1, 'line_total' => 1,
        ]);
    }

    private function url(): string
    {
        return "/api/v1/products/{$this->product->id}/reviews";
    }

    public function test_a_customer_reviews_a_delivered_product(): void
    {
        $customer = User::factory()->create(['name' => 'Sophea Chan']);
        $this->order($customer, $this->product);
        Sanctum::actingAs($customer);

        $this->postJson($this->url(), ['rating' => 5, 'comment' => 'Very sweet.'])
            ->assertCreated()
            ->assertJsonPath('data.name', 'Sophea')
            ->assertJsonPath('data.rating', 5)
            ->assertJsonPath('data.comment', 'Very sweet.')
            ->assertJsonMissingPath('data.user_id');
    }

    public function test_reviewing_again_replaces_the_review(): void
    {
        $customer = User::factory()->create();
        $this->order($customer, $this->product);
        Sanctum::actingAs($customer);

        $this->postJson($this->url(), ['rating' => 5, 'comment' => 'Good.'])->assertCreated();
        $this->postJson($this->url(), ['rating' => 2])
            ->assertOk()
            ->assertJsonPath('data.rating', 2)
            ->assertJsonPath('data.comment', null);

        $this->assertDatabaseCount('reviews', 1);
    }

    public function test_only_customers_who_received_the_product_can_review(): void
    {
        $customer = User::factory()->create();
        $this->order($customer, $this->product, Order::OUT_FOR_DELIVERY); // not here yet
        $this->order($customer, Product::factory()->create()); // another product
        $this->order(User::factory()->create(), $this->product); // another customer
        Sanctum::actingAs($customer);

        $this->postJson($this->url(), ['rating' => 5])
            ->assertForbidden()
            ->assertJsonPath('message', 'You can review a product after it is delivered to you.');
        $this->assertDatabaseCount('reviews', 0);
    }

    public function test_farmers_cannot_review_their_own_product(): void
    {
        $user = User::factory()->create();
        $farm = Farmer::factory()->create(['user_id' => $user->id]);
        $this->product->update(['farmer_id' => $farm->id]);
        $this->order($user, $this->product);
        Sanctum::actingAs($user);

        $this->postJson($this->url(), ['rating' => 5])->assertForbidden();
        $this->assertDatabaseCount('reviews', 0);
    }

    public function test_guests_cannot_review(): void
    {
        $this->postJson($this->url(), ['rating' => 5])->assertUnauthorized();
    }

    #[DataProvider('invalidReviews')]
    public function test_checks_the_review(array $body, string $field): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->postJson($this->url(), $body)->assertUnprocessable()->assertJsonValidationErrors($field);
    }

    public static function invalidReviews(): array
    {
        return [
            'no stars' => [['comment' => 'Nice'], 'rating'],
            'zero stars' => [['rating' => 0], 'rating'],
            'six stars' => [['rating' => 6], 'rating'],
            'half stars' => [['rating' => 4.5], 'rating'],
            'long comment' => [['rating' => 5, 'comment' => str_repeat('a', 1001)], 'comment'],
        ];
    }

    public function test_the_product_shows_its_rating_and_latest_reviews(): void
    {
        foreach ([5, 5, 4] as $rating) {
            Review::factory()->for($this->product)->create(['rating' => $rating]);
        }
        Review::factory()->create(['rating' => 1]); // another product

        $this->getJson("/api/v1/products/{$this->product->id}")
            ->assertOk()
            ->assertJsonPath('data.rating', 4.7)
            ->assertJsonPath('data.review_count', 3)
            ->assertJsonCount(3, 'data.reviews')
            ->assertJsonPath('data.reviews.0.rating', 4);
    }

    public function test_a_product_without_reviews_has_no_rating(): void
    {
        $this->getJson("/api/v1/products/{$this->product->id}")
            ->assertOk()
            ->assertJsonPath('data.rating', null)
            ->assertJsonPath('data.review_count', 0)
            ->assertJsonPath('data.reviews', []);
    }

    public function test_lists_reviews_in_pages(): void
    {
        Review::factory()->count(21)->for($this->product)->create();

        $this->getJson("/api/v1/products/{$this->product->id}")
            ->assertJsonPath('data.review_count', 21)
            ->assertJsonCount(20, 'data.reviews');
        $this->getJson($this->url())->assertOk()->assertJsonCount(20, 'data')->assertJsonPath('meta.total', 21);
        $this->getJson($this->url().'?page=2')->assertJsonCount(1, 'data');
    }

    public function test_reviews_of_hidden_products_are_not_listed(): void
    {
        $this->product->update(['status' => Product::PAUSED]);

        $this->getJson($this->url())->assertNotFound();
    }
}
