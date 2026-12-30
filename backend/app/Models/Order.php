<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Scope;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'number', 'user_id', 'status', 'payment_method', 'payment_status',
    'address_label', 'address_line', 'phone', 'delivery_on', 'delivery_window',
    'subtotal', 'delivery_fee', 'total',
])]
class Order extends Model
{
    /** Delivery days and order numbers follow the time in Cambodia. */
    public const TIMEZONE = 'Asia/Phnom_Penh';

    /** Where the order is: placed, then each step the farms and driver take. */
    public const PLACED = 'placed';

    public const CONFIRMED = 'confirmed';

    public const PREPARING = 'preparing';

    public const OUT_FOR_DELIVERY = 'out_for_delivery';

    public const DELIVERED = 'delivered';

    public const CANCELLED = 'cancelled';

    public const CASH = 'cash';

    /** Ways to pay the app lists. */
    public const PAYMENT_METHODS = ['cash', 'aba_khqr', 'bakong_khqr', 'card', 'aba_pay', 'alipay', 'wechat'];

    /** What POST /orders takes. The others are paid first, through POST /payway/payments. */
    public const PAYABLE_METHODS = [self::CASH];

    /** Delivery windows customers can pick at checkout. */
    public const WINDOWS = [
        'today' => '4:00 – 6:00 PM',
        'tomorrow' => '8:00 – 10:00 AM',
    ];

    protected function casts(): array
    {
        return [
            'delivery_on' => 'date',
            'subtotal' => 'decimal:2',
            'delivery_fee' => 'decimal:2',
            'total' => 'decimal:2',
        ];
    }

    /** With the products, their farms and listings, for the order screens. */
    #[Scope]
    protected function withDetails(Builder $query): void
    {
        $query->with(['items.farmer', 'items.product']);
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** @return HasMany<OrderItem, $this> */
    public function items(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }
}
