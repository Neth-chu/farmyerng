import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../data/auth_session.dart';
import '../../data/farmer_api.dart';
import '../../theme/brand.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/farmer_picture.dart';
import '../../widgets/seller/seller_form.dart';
import '../../widgets/skeleton.dart';
import 'upload_product_screen.dart';

/// Figma "01 Seller dashboard": the farmer's home tab.
class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  FarmerDashboard? _data;
  String? _error;
  SalesPeriod _period = SalesPeriod.weekly;

  @override
  void initState() {
    super.initState();
    FarmerApi.productsChanged.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    FarmerApi.productsChanged.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final token = AuthSession.instance.token;
    if (token == null) {
      setState(() => _error = 'Please sign in again.');
      return;
    }
    try {
      final data = await FarmerApi.instance.dashboard(token);
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    }
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return ColoredBox(
      color: SellerColors.surface,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                _Header(
                  farmName: data?.farmName ?? '',
                  loading: data == null && _error == null,
                ),
                Expanded(
                  child: data == null
                      ? _error == null
                            ? const _DashboardSkeleton()
                            : _LoadError(message: _error!, onRetry: _retry)
                      : RefreshIndicator(
                          color: SellerColors.primary,
                          onRefresh: _load,
                          child: _Content(
                            data: data,
                            period: _period,
                            onPeriod: (p) => setState(() => _period = p),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _label = TextStyle(
  fontSize: 14,
  height: 20 / 14,
  fontWeight: FontWeight.w600,
  color: SellerColors.text,
);
const _heading = TextStyle(
  fontSize: 18,
  height: 24 / 18,
  fontWeight: FontWeight.w700,
  color: SellerColors.text,
);
const _caption = TextStyle(
  fontSize: 13,
  height: 18 / 13,
  color: SellerColors.muted,
);
const _micro = TextStyle(
  fontSize: 12,
  height: 16 / 12,
  fontWeight: FontWeight.w600,
  color: SellerColors.muted,
);

BoxDecoration _card(double radius) => BoxDecoration(
  color: SellerColors.card,
  border: Border.all(color: SellerColors.border),
  borderRadius: BorderRadius.circular(radius),
);

class _Header extends StatelessWidget {
  const _Header({required this.farmName, required this.loading});

  final String farmName;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final name = AuthSession.instance.user?.name ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(
        children: [
          const ClipOval(
            child: SizedBox.square(dimension: 48, child: FarmerPicture()),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _heading,
                ),
                if (loading)
                  const Skeleton(
                    label: null,
                    child: SizedBox(
                      height: 18,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Bone(width: 72, height: 12),
                      ),
                    ),
                  )
                else if (farmName.isNotEmpty)
                  Text(
                    farmName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _caption,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: 'Language: English',
            excludeSemantics: true,
            child: Material(
              color: SellerColors.card,
              shape: const StadiumBorder(
                side: BorderSide(color: SellerColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => showComingSoon(context, 'Khmer'),
                child: SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SvgPicture.asset('assets/icons/globe.svg'),
                        const SizedBox(width: 6),
                        Text(
                          'EN',
                          style: _label.copyWith(color: SellerColors.greenText),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _HeaderButton(
            label: 'Messages',
            onTap: () => showComingSoon(context, 'Messages'),
            child: SvgPicture.asset('assets/icons/seller_messages.svg'),
          ),
          const SizedBox(width: 12),
          _HeaderButton(
            label: 'Notifications',
            onTap: () => showComingSoon(context, 'Notifications'),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: SellerColors.card,
                shape: BoxShape.circle,
                border: Border.all(color: SellerColors.border),
              ),
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: SvgPicture.asset('assets/icons/seller_bell.svg'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox.square(dimension: 44, child: child),
      ),
    );
  }
}

/// The dashboard's button, store card, numbers and actions, while they load.
class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 20);
    const stat = Expanded(
      child: SkeletonCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Bone(width: 36, height: 36, radius: 12),
            ),
            SizedBox(height: 12),
            SkeletonLines([0.5], height: 22),
            SizedBox(height: 10),
            SkeletonLines([0.8, 0.6], height: 12),
          ],
        ),
      ),
    );
    const action = Expanded(child: Bone(height: 56, radius: 14));
    const between = SizedBox(width: 12);
    return Skeleton(
      label: 'Loading your dashboard',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: const [
          Bone(height: 52, radius: 14),
          gap,
          SkeletonCard(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Bone(width: 40, height: 40, radius: 12),
                between,
                Expanded(child: SkeletonLines([0.35, 0.6], height: 12)),
              ],
            ),
          ),
          gap,
          Row(children: [stat, between, stat]),
          SizedBox(height: 12),
          Row(children: [stat, between, stat]),
          gap,
          SkeletonLines([0.4], height: 18),
          SizedBox(height: 12),
          Row(children: [action, between, action]),
          SizedBox(height: 12),
          Row(children: [action, between, action]),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Could not load your dashboard',
              textAlign: TextAlign.center,
              style: _heading,
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: _caption),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: SellerColors.greenText,
                side: const BorderSide(color: SellerColors.border),
                minimumSize: const Size(120, 44),
                shape: const StadiumBorder(),
                textStyle: _label,
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({
    required this.data,
    required this.period,
    required this.onPeriod,
  });

  final FarmerDashboard data;
  final SalesPeriod period;
  final ValueChanged<SalesPeriod> onPeriod;

  @override
  Widget build(BuildContext context) {
    void soon(String what) => showComingSoon(context, what);
    const gap = SizedBox(height: 20);
    final stock = data.stockAmount;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: () => UploadProductScreen.open(context),
            style: FilledButton.styleFrom(
              backgroundColor: SellerColors.primary,
              foregroundColor: SellerColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontFamily: Fonts.inter,
                fontSize: 16,
                height: 22 / 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Upload new product'),
          ),
        ),
        gap,
        _MyStore(
          subtitle: data.farmName.isEmpty
              ? '${data.activeProducts} for sale'
              : '${data.farmName}, ${data.activeProducts} for sale',
          onTap: () => soon('Your store page'),
        ),
        gap,
        _StatRow(
          left: _Stat(
            icon: 'box_stat',
            value: '${data.totalProducts}',
            label: 'Total products',
            detail: '${data.activeProducts} active',
          ),
          right: _Stat(
            icon: 'orders_stat',
            value: '${data.totalOrders}',
            label: 'Total orders',
            detail: data.totalOrders == 0
                ? 'No orders yet'
                : '${data.ordersToday} new today',
          ),
        ),
        const SizedBox(height: 12),
        _StatRow(
          left: _Stat(
            icon: 'dollar_stat',
            value: formatDollars(data.totalSales),
            label: 'Total sales',
            detail: data.salesSince == null
                ? 'No sales yet'
                : 'Since ${data.salesSince}',
          ),
          right: _Stat(
            icon: 'leaf_stat',
            value: stock == null
                ? '—'
                : '${_amount(stock)} ${data.stockUnit ?? ''}'.trim(),
            label: 'Available stock',
            detail: stock == null ? 'Not tracked yet' : 'Across all products',
          ),
        ),
        gap,
        const Text('Quick actions', style: _heading),
        const SizedBox(height: 12),
        _ActionRow(
          left: _Action(
            'plus',
            'Upload product',
            () => UploadProductScreen.open(context),
          ),
          right: _Action(
            'box_q',
            'Manage products',
            () => soon('Managing products'),
          ),
        ),
        const SizedBox(height: 12),
        _ActionRow(
          left: _Action('orders_q', 'View orders', () => soon('Orders')),
          right: _Action('chart', 'Sales report', () => soon('Sales report')),
        ),
        const SizedBox(height: 12),
        _ActionRow(
          left: _Action('leaf_q', 'Manage stock', () => soon('Managing stock')),
          right: _Action('dollar_q', 'Earnings', () => soon('Earnings')),
        ),
        gap,
        DecoratedBox(
          decoration: _card(16),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Recent orders', style: _heading),
                SizedBox(height: 14),
                Text(
                  'No orders yet. New orders from customers will show here.',
                  style: _caption,
                ),
              ],
            ),
          ),
        ),
        gap,
        _SalesOverview(
          period: period,
          points: data.overview[period] ?? const [],
          onPeriod: onPeriod,
        ),
      ],
    );
  }

  static String _amount(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
}

class _MyStore extends StatelessWidget {
  const _MyStore({required this.subtitle, required this.onTap});

  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SellerColors.card,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: SellerColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                const _IconTile('store'),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('My store', style: _label),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _micro,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SvgPicture.asset('assets/icons/seller_chevron.svg'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 40 px soft green tile holding a 20 px seller icon.
class _IconTile extends StatelessWidget {
  const _IconTile(this.icon);

  final String icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: SellerColors.softGreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SvgPicture.asset('assets/icons/seller_$icon.svg'),
    );
  }
}

class _Stat {
  const _Stat({
    required this.icon,
    required this.value,
    required this.label,
    required this.detail,
  });

  final String icon;
  final String value;
  final String label;
  final String detail;
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.left, required this.right});

  final _Stat left;
  final _Stat right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _StatCard(left)),
          const SizedBox(width: 12),
          Expanded(child: _StatCard(right)),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.stat);

  final _Stat stat;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: _card(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SvgPicture.asset('assets/icons/seller_${stat.icon}.svg'),
            const SizedBox(height: 8),
            Text(
              stat.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 22,
                height: 28 / 22,
                fontWeight: FontWeight.w700,
                color: SellerColors.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(stat.label, style: _label),
            const SizedBox(height: 2),
            Text(stat.detail, style: _caption),
          ],
        ),
      ),
    );
  }
}

class _Action {
  const _Action(this.icon, this.label, this.onTap);

  final String icon;
  final String label;
  final VoidCallback onTap;
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.left, required this.right});

  final _Action left;
  final _Action right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _ActionTile(left)),
          const SizedBox(width: 12),
          Expanded(child: _ActionTile(right)),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile(this.action);

  final _Action action;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SellerColors.card,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: SellerColors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: action.onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _IconTile(action.icon),
              const SizedBox(height: 8),
              Text(action.label, style: _label),
            ],
          ),
        ),
      ),
    );
  }
}

class _SalesOverview extends StatelessWidget {
  const _SalesOverview({
    required this.period,
    required this.points,
    required this.onPeriod,
  });

  final SalesPeriod period;
  final List<SalesPoint> points;
  final ValueChanged<SalesPeriod> onPeriod;

  @override
  Widget build(BuildContext context) {
    final total = points.fold<double>(0, (sum, p) => sum + p.amount);
    return DecoratedBox(
      decoration: _card(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Sales overview', style: _heading),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in SalesPeriod.values)
                  SellerChoiceChip(
                    label: p.label,
                    selected: p == period,
                    onTap: () => onPeriod(p),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              formatDollars(total),
              style: const TextStyle(
                fontSize: 28,
                height: 34 / 28,
                fontWeight: FontWeight.w700,
                color: SellerColors.text,
              ),
            ),
            Text(period.caption, style: _caption),
            const SizedBox(height: 14),
            _BarChart(points: points),
          ],
        ),
      ),
    );
  }
}

/// Bars scaled to the best period (110 px); the best one is darker and
/// shows its amount. With no sales the bars stay as low stubs.
class _BarChart extends StatelessWidget {
  const _BarChart({required this.points});

  final List<SalesPoint> points;

  static const _maxBar = 110.0;
  static const _stub = 4.0;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final max = points.map((p) => p.amount).reduce((a, b) => a > b ? a : b);
    final best = max > 0 ? points.indexWhere((p) => p.amount == max) : -1;

    final chart = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < points.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: _maxBar + 22,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (i == best) ...[
                        Text(
                          formatDollars(points[i].amount),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          style: _micro.copyWith(color: SellerColors.greenText),
                        ),
                        const SizedBox(height: 6),
                      ],
                      Container(
                        height: max > 0
                            ? (points[i].amount / max * _maxBar).clamp(
                                _stub,
                                _maxBar,
                              )
                            : _stub,
                        decoration: BoxDecoration(
                          color: i == best
                              ? SellerColors.primary
                              : max > 0
                              ? SellerColors.secondary
                              : SellerColors.border,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  points[i].label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: _micro,
                ),
              ],
            ),
          ),
        ],
      ],
    );
    if (max > 0) return chart;
    return Stack(
      children: [
        chart,
        const Positioned(
          left: 0,
          right: 0,
          top: 40,
          child: Text(
            'Your sales will show here.',
            textAlign: TextAlign.center,
            style: _caption,
          ),
        ),
      ],
    );
  }
}
