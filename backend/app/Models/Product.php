<?php

namespace App\Models;

use Database\Factories\ProductFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Scope;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'farmer_id', 'category_id', 'name', 'emoji', 'tint', 'price', 'unit', 'is_available',
    'description', 'variety', 'province', 'district', 'commune', 'village',
    'min_order', 'wholesale_price', 'bulk_discount',
    'stock_quantity', 'stock_unit', 'low_stock_alert', 'harvested_on', 'next_harvest_on', 'availability',
    'is_organic', 'chemical_free', 'production_method', 'quality_grade',
    'farm_pickup', 'delivery', 'delivery_areas', 'delivery_fee', 'delivery_time', 'pickup_location', 'contact_phone',
    'status', 'publish_at',
])]
class Product extends Model
{
    /** @use HasFactory<ProductFactory> */
    use HasFactory;

    public const PUBLISHED = 'published';

    public const DRAFT = 'draft';

    public const SCHEDULED = 'scheduled';

    /** Hidden by the farmer for now ("Pause listing"). */
    public const PAUSED = 'paused';

    /** Statuses a new listing can be created with. */
    public const STATUSES = [self::PUBLISHED, self::DRAFT, self::SCHEDULED];

    /** Selling and stock units; the app shows "Per kg" etc. */
    public const UNITS = ['kg', '100 g', 'bunch', 'piece', 'box', 'sack'];

    public const AVAILABILITY = ['available', 'limited', 'out_of_stock', 'seasonal'];

    public const PRODUCTION_METHODS = ['traditional', 'organic', 'greenhouse', 'hydroponic', 'mixed'];

    public const QUALITY_GRADES = ['A', 'B', 'C'];

    public const MAX_PHOTOS = 6;

    protected function casts(): array
    {
        return [
            'price' => 'decimal:2',
            'is_available' => 'boolean',
            'min_order' => 'decimal:2',
            'wholesale_price' => 'decimal:2',
            'bulk_discount' => 'integer',
            'stock_quantity' => 'decimal:2',
            'low_stock_alert' => 'decimal:2',
            'harvested_on' => 'date',
            'next_harvest_on' => 'date',
            'is_organic' => 'boolean',
            'chemical_free' => 'boolean',
            'farm_pickup' => 'boolean',
            'delivery' => 'boolean',
            'delivery_areas' => 'array',
            'delivery_fee' => 'decimal:2',
            'publish_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<Farmer, $this> */
    public function farmer(): BelongsTo
    {
        return $this->belongsTo(Farmer::class);
    }

    /** @return BelongsTo<Category, $this> */
    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }

    /** @return HasMany<ProductPhoto, $this> */
    public function photos(): HasMany
    {
        return $this->hasMany(ProductPhoto::class)->orderBy('position');
    }

    /** @return HasMany<Review, $this> */
    public function reviews(): HasMany
    {
        return $this->hasMany(Review::class);
    }

    /** @return HasMany<OrderItem, $this> */
    public function orderItems(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    /**
     * Listings customers may see: published, or scheduled and due, from a
     * real farm (see Farmer::real).
     */
    #[Scope]
    protected function published(Builder $query): void
    {
        $query->where(fn (Builder $q) => $q
            ->where('status', self::PUBLISHED)
            ->orWhere(fn (Builder $s) => $s->where('status', self::SCHEDULED)->where('publish_at', '<=', now())))
            ->whereHas('farmer', fn (Builder $f) => $f->real());
    }

    #[Scope]
    protected function available(Builder $query): void
    {
        $query->where('is_available', true);
    }

    #[Scope]
    protected function inCategory(Builder $query, ?string $slug): void
    {
        $query->when($slug && $slug !== 'all', fn (Builder $q) => $q->whereRelation('category', 'slug', $slug));
    }

    /** Only products someone ordered, the most ordered first. Cancelled orders don't count. */
    #[Scope]
    protected function popular(Builder $query): void
    {
        $counted = fn (Builder $q) => $q->whereRelation('order', 'status', '!=', Order::CANCELLED);

        $query
            ->whereHas('orderItems', $counted)
            ->withCount(['orderItems as orders_count' => $counted])
            ->orderByDesc('orders_count');
    }

    /** Matches the product name or the farm's name. */
    #[Scope]
    protected function search(Builder $query, ?string $term): void
    {
        $term = trim((string) $term);

        $query->when($term !== '', function (Builder $q) use ($term) {
            $like = '%'.mb_strtolower($term).'%';
            $q->where(fn (Builder $w) => $w
                ->whereRaw('LOWER(name) LIKE ?', [$like])
                ->orWhereHas('farmer', fn (Builder $f) => $f->whereRaw('LOWER(name) LIKE ?', [$like])));
        });
    }
}
