import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/auth_session.dart';
import '../data/farmer_api.dart' show FormApiException;
import '../data/order_api.dart';
import '../theme/brand.dart';
import '../widgets/auth/auth_controls.dart';
import '../widgets/skeleton.dart';
import '../widgets/summary_card.dart';
import 'choose_account_screen.dart';
import 'order_details_screen.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "19 Dec 2026"
String orderDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "19 Dec"
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// The coloured status pill on an order: label, background, text.
(String, Color, Color) orderBadge(CustomerOrder o) {
  if (o.paymentStatus == 'failed') {
    return ('Payment failed', SellerColors.softError, SellerColors.error);
  }
  if (o.paymentStatus == 'refunded') {
    return ('Refunded', SellerColors.neutral, SellerColors.muted);
  }
  if (o.paymentStatus == 'review') {
    return (
      'Payment in review',
      SellerColors.softOrange,
      SellerColors.orangeText,
    );
  }
  if (o.status == OrderStatus.cancelled) {
    return ('Cancelled', SellerColors.softError, SellerColors.error);
  }
  if (o.status == OrderStatus.delivered) {
    return ('Delivered', SellerColors.neutral, SellerColors.muted);
  }
  if (o.paymentMethod != PaymentMethod.cash && o.paymentStatus == 'unpaid') {
    return (
      'Payment pending',
      SellerColors.softOrange,
      SellerColors.orangeText,
    );
  }
  return (o.status.label, SellerColors.softGreen, SellerColors.greenText);
}

/// Figma "Customer · Orders": current and past orders, newest first.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.active = true, this.onShop});

  /// Whether the Orders tab is showing; orders load the first time it is.
  final bool active;

  /// Opens the shop from the empty list.
  final VoidCallback? onShop;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<CustomerOrder>? _orders;
  String? _error;
  bool _loading = false;

  /// Set when the list may be out of date (new order, new sign-in).
  bool _stale = true;

  @override
  void initState() {
    super.initState();
    AuthSession.instance.addListener(_changed);
    OrderApi.ordersChanged.addListener(_changed);
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(OrdersScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && _stale) _load();
  }

  @override
  void dispose() {
    AuthSession.instance.removeListener(_changed);
    OrderApi.ordersChanged.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    _stale = true;
    if (!AuthSession.instance.isSignedIn) {
      setState(() {
        _orders = null;
        _error = null;
      });
    } else if (widget.active) {
      _load();
    }
  }

  Future<void> _load() async {
    final token = AuthSession.instance.token;
    if (token == null || _loading) return;
    _stale = false;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await OrderApi.instance.orders(token);
      if (mounted) setState(() => _orders = orders);
    } on FormApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _open(CustomerOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => OrderDetailsScreen(order: order)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = AuthSession.instance.isSignedIn;
    final orders = _orders;
    final List<Widget> body;
    if (!signedIn) {
      body = [
        _Message(
          emoji: '🧾',
          title: 'Sign in to see your orders',
          text: 'Your orders and their delivery progress show here.',
          action: 'Sign in',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ChooseAccountTypeScreen(),
            ),
          ),
        ),
      ];
    } else if (orders == null && _error != null) {
      body = [
        _Message(
          emoji: '📡',
          title: 'Could not load your orders',
          text: _error!,
          action: 'Try again',
          onAction: _load,
        ),
      ];
    } else if (orders == null && !_loading) {
      // Not opened yet; loads when the tab shows.
      body = const [];
    } else if (orders == null) {
      body = const [_OrdersSkeleton()];
    } else if (orders.isEmpty) {
      body = [
        _Message(
          emoji: '🧺',
          title: 'No orders yet',
          text: 'Your orders show here after checkout.',
          action: widget.onShop == null ? null : 'Browse fresh picks',
          onAction: widget.onShop,
        ),
      ];
    } else {
      body = [
        const _InvoiceHistoryLink(),
        for (final order in orders) ...[
          const SizedBox(height: 16),
          _OrderCard(order: order, onOpen: () => _open(order)),
        ],
      ];
    }

    return ColoredBox(
      color: Brand.cream,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              color: SellerColors.primary,
              onRefresh: signedIn ? _load : () async {},
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  20,
                  13,
                  20,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  const Text(
                    'My orders',
                    style: TextStyle(
                      fontSize: 35,
                      height: 42 / 35,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.2,
                      color: SellerColors.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Track current orders and see past ones.',
                    style: TextStyle(
                      fontSize: 15,
                      height: 22 / 15,
                      color: SellerColors.muted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...body,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The invoice link and three order cards, while they load.
class _OrdersSkeleton extends StatelessWidget {
  const _OrdersSkeleton();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      label: 'Loading your orders',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Bone(height: 50, radius: 17),
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: SkeletonCard(
                radius: 17,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: SkeletonLines([0.8])),
                        Bone(width: 88, height: 24, radius: 12),
                      ],
                    ),
                    SizedBox(height: 12),
                    Row(
                      children: [
                        Bone(width: 56, height: 56, radius: 12),
                        SizedBox(width: 12),
                        Expanded(child: SkeletonLines([0.8, 0.4])),
                      ],
                    ),
                    SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(child: SkeletonLines([0.35], height: 18)),
                        Bone(width: 84, height: 18),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _InvoiceHistoryLink extends StatelessWidget {
  const _InvoiceHistoryLink();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SellerColors.softGreen,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showComingSoon(context, 'Invoice history'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SvgPicture.asset(
                'assets/icons/orders_invoice.svg',
                width: 22,
                height: 22,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Invoice history',
                  style: TextStyle(
                    fontSize: 14,
                    height: 20 / 14,
                    fontWeight: FontWeight.w600,
                    color: SellerColors.greenText,
                  ),
                ),
              ),
              SvgPicture.asset(
                'assets/icons/orders_chevron.svg',
                width: 18,
                height: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Emoji on the product's colour (the app's stand-in for product photos).
class OrderThumb extends StatelessWidget {
  const OrderThumb({super.key, required this.line, this.size = 56});

  final OrderLine? line;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: line?.tint ?? SellerColors.softGreen,
        borderRadius: BorderRadius.circular(size > 50 ? 12 : 10),
      ),
      child: Text(line?.emoji ?? '🧺', style: TextStyle(fontSize: size * 0.55)),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onOpen});

  final CustomerOrder order;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final (badge, badgeFill, badgeText) = orderBadge(order);
    final placed = order.placedAt;
    final paymentIssue =
        order.paymentStatus == 'failed' ||
        order.paymentStatus == 'refunded' ||
        order.paymentStatus == 'review' ||
        (order.paymentMethod != PaymentMethod.cash &&
            order.paymentStatus == 'unpaid');
    final action = !order.status.isActive
        ? 'View details'
        : paymentIssue
        ? 'View status'
        : 'Track order';
    return Semantics(
      button: true,
      label:
          '${order.number}, $badge. ${order.title}, ${dollars(order.total)}. '
          '$action',
      excludeSemantics: true,
      child: Material(
        color: Brand.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(17),
          side: const BorderSide(color: SellerColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.number,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 20 / 14,
                          fontWeight: FontWeight.w600,
                          color: SellerColors.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeFill,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          fontSize: 12,
                          height: 16 / 12,
                          fontWeight: FontWeight.w600,
                          color: badgeText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OrderThumb(line: order.lines.firstOrNull),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 22 / 16,
                              fontWeight: FontWeight.w600,
                              color: SellerColors.text,
                            ),
                          ),
                          if (placed != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              orderDate(placed),
                              style: const TextStyle(
                                fontSize: 13,
                                height: 18 / 13,
                                color: SellerColors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      dollars(order.total),
                      style: const TextStyle(
                        fontSize: 18,
                        height: 24 / 18,
                        fontWeight: FontWeight.w700,
                        color: SellerColors.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  height: 44,
                  width: double.infinity,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Brand.cream,
                    border: Border.all(color: SellerColors.border),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(
                    action,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 20 / 14,
                      fontWeight: FontWeight.w600,
                      color: SellerColors.greenText,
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

/// Signed out, empty or failed: an emoji, a title, a line and a button.
class _Message extends StatelessWidget {
  const _Message({
    required this.emoji,
    required this.title,
    required this.text,
    this.action,
    this.onAction,
  });

  final String emoji;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: SellerColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: SellerColors.muted),
          ),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 20),
            GreenButton(label: action!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}
