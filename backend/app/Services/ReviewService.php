<?php

namespace App\Services;

use App\Models\Order;
use App\Models\Product;
use App\Models\Review;
use App\Models\User;
use Illuminate\Auth\Access\AuthorizationException;

class ReviewService
{
    /**
     * Saves the customer's review. Reviewing the same product again replaces
     * the earlier review.
     *
     * @param  array{rating: int, comment?: string|null}  $data
     *
     * @throws AuthorizationException when the customer may not review it
     */
    public function save(User $user, Product $product, array $data): Review
    {
        if ($user->farmer !== null && $user->farmer->id === $product->farmer_id) {
            throw new AuthorizationException('You cannot review your own product.');
        }

        if (! $this->hasReceived($user, $product)) {
            throw new AuthorizationException('You can review a product after it is delivered to you.');
        }

        return $product->reviews()->updateOrCreate(
            ['user_id' => $user->id],
            ['rating' => $data['rating'], 'comment' => $data['comment'] ?? null],
        );
    }

    private function hasReceived(User $user, Product $product): bool
    {
        return $user->orders()
            ->where('status', Order::DELIVERED)
            ->whereRelation('items', 'product_id', $product->id)
            ->exists();
    }
}
