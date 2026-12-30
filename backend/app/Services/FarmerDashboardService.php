<?php

namespace App\Services;

use App\Models\Farmer;
use Illuminate\Support\Carbon;

/**
 * The numbers on a farmer's dashboard.
 *
 * Products and stock come from the database. Orders and sales are not
 * stored yet, so they come back as zero or empty until those tables exist.
 */
class FarmerDashboardService
{
    /**
     * @return array{
     *     farmer: Farmer,
     *     products: array{total: int, active: int},
     *     orders: array{total: int, today: int, recent: list<array<string, mixed>>},
     *     sales: array{total: float, since: ?string, overview: array<string, list<array{label: string, amount: float}>>},
     *     stock: ?array{amount: float, unit: string},
     * }
     */
    public function summary(Farmer $farmer, ?Carbon $now = null): array
    {
        $now ??= Carbon::now();

        $farmer->loadCount([
            'products',
            'products as active_products_count' => fn ($q) => $q->published()->available(),
        ]);

        return [
            'farmer' => $farmer,
            'products' => [
                'total' => (int) $farmer->products_count,
                'active' => (int) $farmer->active_products_count,
            ],
            'orders' => ['total' => 0, 'today' => 0, 'recent' => []],
            'sales' => [
                'total' => 0.0,
                'since' => null,
                'overview' => [
                    'daily' => $this->series($this->todaySlots($now)),
                    'weekly' => $this->series($this->lastDays($now, 7)),
                    'monthly' => $this->series($this->lastMonths($now, 6)),
                ],
            ],
            'stock' => $this->stock($farmer),
        ];
    }

    /**
     * Total stock when every stocked product uses the same unit ("1,250 kg");
     * with mixed units, how many products have stock. Null when none do.
     *
     * @return ?array{amount: float, unit: string}
     */
    private function stock(Farmer $farmer): ?array
    {
        $totals = $farmer->products()
            ->whereNotNull('stock_quantity')
            ->whereNotNull('stock_unit')
            ->groupBy('stock_unit')
            ->selectRaw('stock_unit, SUM(stock_quantity) as total, SUM(CASE WHEN stock_quantity > 0 THEN 1 ELSE 0 END) as stocked')
            ->get();

        if ($totals->isEmpty()) {
            return null;
        }
        if ($totals->count() === 1) {
            return ['amount' => round((float) $totals[0]->total, 2), 'unit' => $totals[0]->stock_unit];
        }

        return ['amount' => (float) $totals->sum('stocked'), 'unit' => 'products in stock'];
    }

    /** @return list<string> Today in 4-hour slots: 12am, 4am, ... 8pm. */
    private function todaySlots(Carbon $now): array
    {
        $start = $now->copy()->startOfDay();

        return array_map(fn (int $i) => $start->copy()->addHours($i * 4)->format('ga'), range(0, 5));
    }

    /** @return list<string> Weekday names, oldest first, ending today. */
    private function lastDays(Carbon $now, int $days): array
    {
        return array_map(fn (int $i) => $now->copy()->subDays($days - 1 - $i)->format('D'), range(0, $days - 1));
    }

    /** @return list<string> Month names, oldest first, ending this month. */
    private function lastMonths(Carbon $now, int $months): array
    {
        $start = $now->copy()->startOfMonth();

        return array_map(fn (int $i) => $start->copy()->subMonthsNoOverflow($months - 1 - $i)->format('M'), range(0, $months - 1));
    }

    /**
     * @param  list<string>  $labels
     * @return list<array{label: string, amount: float}>
     */
    private function series(array $labels): array
    {
        return array_map(fn (string $label) => ['label' => $label, 'amount' => 0.0], $labels);
    }
}
