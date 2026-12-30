<?php

namespace App\Services;

use App\Models\Category;
use App\Models\Farmer;
use App\Models\Order;
use App\Models\Product;
use Illuminate\Support\Carbon;

class AdminOverviewService
{
    public function overview(string $period): array
    {
        $today = Carbon::now(Order::TIMEZONE);
        $monthly = $period === 'month';
        $series = collect(range($monthly ? 5 : 6, 0))->map(function (int $offset) use ($today, $monthly) {
            $start = $monthly ? $today->copy()->startOfMonth()->subMonthsNoOverflow($offset) : $today->copy()->startOfDay()->subDays($offset);
            $end = $monthly ? $start->copy()->addMonth() : $start->copy()->addDay();

            return [
                'label' => $start->format($monthly ? 'M' : 'D'),
                'date' => $start->format($monthly ? 'F Y' : 'M j, Y'),
                'total' => (float) Order::where('payment_status', 'paid')->where('status', '!=', Order::CANCELLED)
                    ->where('created_at', '>=', $start->copy()->utc())->where('created_at', '<', $end->copy()->utc())->sum('total'),
            ];
        });

        return [
            'revenue' => (float) Order::where('payment_status', 'paid')->where('status', '!=', Order::CANCELLED)->sum('total'),
            'orderCount' => Order::count(),
            'farmerCount' => Farmer::count(),
            'productCount' => Product::published()->available()->count(),
            'pendingCount' => Order::where('status', Order::PLACED)->count(),
            'series' => $series,
            'recentOrders' => Order::with('user')->latest('id')->limit(5)->get(),
            'topCategories' => Category::withCount(['products' => fn ($q) => $q->published()->available()])
                ->orderByDesc('products_count')->limit(4)->get(),
            'farmers' => Farmer::withCount('products')->orderByDesc('products_count')->limit(3)->get(),
        ];
    }

    public function listing(string $section, array $filters): array
    {
        $q = trim($filters['q'] ?? '');

        return match ($section) {
            'products' => [
                'records' => Product::with(['farmer', 'category', 'photos'])->search($q)->latest('id')->paginate(12)->withQueryString(),
                'categories' => Category::orderBy('sort_order')->orderBy('name')->get(),
            ],
            'categories' => ['records' => Category::withCount('products')
                ->when($q !== '', fn ($query) => $query->whereRaw('LOWER(name) LIKE ?', ['%'.mb_strtolower($q).'%']))
                ->orderBy('sort_order')->orderBy('name')->paginate(12)->withQueryString()],
            'farmers' => ['records' => Farmer::withCount('products')
                ->when($q !== '', fn ($query) => $query->whereRaw('LOWER(name) LIKE ?', ['%'.mb_strtolower($q).'%']))
                ->orderBy('name')->paginate(12)->withQueryString()],
            'orders' => ['records' => Order::with('user')
                ->when($q !== '', fn ($query) => $query->where(fn ($query) => $query
                    ->whereRaw('LOWER(number) LIKE ?', ['%'.mb_strtolower($q).'%'])
                    ->orWhereHas('user', fn ($user) => $user->whereRaw('LOWER(name) LIKE ?', ['%'.mb_strtolower($q).'%']))))
                ->when($filters['status'] ?? null, fn ($query, $status) => $query->where('status', $status))
                ->latest('id')->paginate(15)->withQueryString()],
            default => [],
        };
    }
}
