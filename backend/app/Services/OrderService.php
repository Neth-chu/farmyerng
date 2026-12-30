<?php

namespace App\Services;

use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class OrderService
{
    /**
     * Places an order from the cart. Prices, delivery fees and stock come from
     * the database, never from the app. Stock is taken off in the same transaction.
     *
     * @param  array{payment_method: string, delivery_slot: string, address: array{label: string, line: string, phone: string}, items: list<array{product_id: int, quantity: int}>}  $data
     */
    public function place(User $user, array $data, bool $pendingPayment = false): Order
    {
        // Two orders placed in the same instant can pick the same number: try again.
        for ($attempt = 1; ; $attempt++) {
            try {
                return DB::transaction(fn () => $this->create($user, $data, $pendingPayment));
            } catch (UniqueConstraintViolationException $e) {
                if ($attempt >= 3) {
                    throw $e;
                }
            }
        }
    }

    private function create(User $user, array $data, bool $pendingPayment): Order
    {
        $quantities = collect($data['items'])->mapWithKeys(fn ($item) => [(int) $item['product_id'] => (int) $item['quantity']]);

        /** @var Collection<int, Product> $products */
        $products = Product::query()
            ->published()
            ->available()
            ->whereNotNull('price')
            ->whereKey($quantities->keys())
            ->orderBy('id')
            ->lockForUpdate()
            ->get()
            ->keyBy('id');

        if ($products->count() !== $quantities->count()) {
            throw ValidationException::withMessages([
                'items' => 'Some items in your cart are no longer available. Remove them and try again.',
            ]);
        }

        foreach ($quantities as $id => $quantity) {
            $product = $products[$id];
            if ($product->stock_quantity !== null && $quantity > (float) $product->stock_quantity) {
                $left = rtrim(rtrim(number_format((float) $product->stock_quantity, 2, '.', ''), '0'), '.');
                throw ValidationException::withMessages([
                    'items' => "Only {$left} {$product->unit} of {$product->name} left.",
                ]);
            }
        }

        $subtotal = $quantities->sum(fn ($quantity, $id) => round((float) $products[$id]->price * $quantity, 2));
        $delivery = $this->deliveryFee($products);
        $slot = $data['delivery_slot'];

        $order = $user->orders()->create([
            'number' => $this->nextNumber(),
            'status' => $pendingPayment ? 'awaiting_payment' : Order::PLACED,
            'payment_method' => $data['payment_method'],
            'payment_status' => $pendingPayment ? 'pending' : 'unpaid',
            'address_label' => $data['address']['label'],
            'address_line' => $data['address']['line'],
            'phone' => $data['address']['phone'],
            'delivery_on' => $slot === 'tomorrow' ? today(Order::TIMEZONE)->addDay()->toDateString() : today(Order::TIMEZONE)->toDateString(),
            'delivery_window' => Order::WINDOWS[$slot],
            'subtotal' => $subtotal,
            'delivery_fee' => $delivery,
            'total' => $subtotal + $delivery,
        ]);

        foreach ($quantities as $id => $quantity) {
            $product = $products[$id];
            $order->items()->create([
                'product_id' => $product->id,
                'farmer_id' => $product->farmer_id,
                'name' => $product->name,
                'emoji' => $product->emoji,
                'unit' => $product->unit,
                'unit_price' => $product->price,
                'quantity' => $quantity,
                'line_total' => round((float) $product->price * $quantity, 2),
            ]);

            if ($product->stock_quantity !== null) {
                $left = max(0, (float) $product->stock_quantity - $quantity);
                $changes = ['stock_quantity' => $left];
                if ($left <= 0) {
                    $changes += ['availability' => 'out_of_stock', 'is_available' => false];
                }
                $product->update($changes);
            }
        }

        return $order->load('items');
    }

    /**
     * Each farm delivers its part once and charges its highest product
     * delivery fee (the app's cart shows the same number).
     *
     * @param  Collection<int, Product>  $products
     */
    private function deliveryFee(Collection $products): float
    {
        return (float) $products
            ->groupBy('farmer_id')
            ->sum(fn (Collection $farm) => $farm
                ->map(fn (Product $p) => $p->delivery && $p->delivery_fee !== null ? (float) $p->delivery_fee : 0.0)
                ->max());
    }

    /** ORD-20261227-001: the date, then a count of the day's orders. */
    private function nextNumber(): string
    {
        $prefix = 'ORD-'.today(Order::TIMEZONE)->format('Ymd').'-';
        $last = Order::query()->where('number', 'like', $prefix.'%')->orderByDesc('number')->value('number');
        $next = $last === null ? 1 : ((int) substr($last, strlen($prefix))) + 1;

        return $prefix.str_pad((string) $next, 3, '0', STR_PAD_LEFT);
    }
}
