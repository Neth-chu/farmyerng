import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/auth_session.dart';
import '../data/farmer_api.dart' show FormApiException;
import '../data/order_api.dart';
import '../theme/brand.dart';
import '../widgets/auth/auth_controls.dart';
import '../widgets/round_back_button.dart';
import '../widgets/summary_card.dart';
import 'invoices/invoice_screen.dart';
import 'orders_screen.dart';

const _cardTitle = TextStyle(
  fontSize: 18,
  height: 24 / 18,
  fontWeight: FontWeight.w700,
  color: SellerColors.text,
);

/// Figma "Customer · Order details": delivery progress, the products and
/// the total. Pull down to check for news.
class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({super.key, required this.order});

  final CustomerOrder order;

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  late CustomerOrder _order = widget.order;
  bool _openingInvoice = false;

  Future<void> _refresh() async {
    final token = AuthSession.instance.token;
    if (token == null) return;
    try {
      final fresh = await OrderApi.instance.order(token, _order.id);
      if (mounted) setState(() => _order = fresh);
    } on FormApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _viewInvoice() async {
    final token = AuthSession.instance.token;
    if (token == null || _openingInvoice) return;
    setState(() => _openingInvoice = true);
    try {
      final invoice = await OrderApi.instance.invoice(token, _order.id);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => InvoiceScreen(invoice: invoice),
        ),
      );
    } on FormApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _openingInvoice = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    return Scaffold(
      backgroundColor: Brand.cream,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              color: SellerColors.primary,
              onRefresh: _refresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 13, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const RoundBackButton(label: 'Back to my orders'),
                        const SizedBox(width: Spacing.three),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Order details',
                                style: TextStyle(
                                  fontSize: 24,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                  color: SellerColors.text,
                                ),
                              ),
                              const SizedBox(height: Spacing.one),
                              Text(
                                o.number,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: SellerColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.four),
                    _Progress(order: o),
                    const SizedBox(height: 16),
                    _Products(order: o),
                    const SizedBox(height: 16),
                    if (o.paymentStatus == 'paid') ...[
                      GreenButton(
                        label: 'View invoice',
                        height: 54,
                        loading: _openingInvoice,
                        onPressed: _viewInvoice,
                      ),
                      const SizedBox(height: 16),
                    ],
                    _LinkButton(
                      icon: 'orders_message',
                      label: 'Message the farmer',
                      color: SellerColors.greenText,
                      onTap: () => showComingSoon(context, 'Chat with farmers'),
                    ),
                    const SizedBox(height: Spacing.two),
                    _LinkButton(
                      icon: 'orders_report',
                      label: 'Report a problem',
                      color: SellerColors.muted,
                      onTap: () =>
                          showComingSoon(context, 'Reporting a problem'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

enum _Step { done, now, todo }

/// Figma "Delivery progress": placed, confirmed, preparing, on the way,
/// delivered.
class _Progress extends StatelessWidget {
  const _Progress({required this.order});

  final CustomerOrder order;

  static const _steps = [
    (OrderStatus.placed, 'Order placed'),
    (OrderStatus.confirmed, 'Confirmed by farmers'),
    (OrderStatus.preparing, 'Preparing'),
    (OrderStatus.outForDelivery, 'Out for delivery'),
    (OrderStatus.delivered, 'Delivered'),
  ];

  /// "4:00 – 6:00 PM" today, "Tomorrow, …" or "28 Dec, …".
  String _arrives() {
    final date = order.deliveryDate;
    if (date == null) return order.deliveryWindow;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = day.difference(today).inDays;
    if (diff == 0) return order.deliveryWindow;
    if (diff == 1) return 'Tomorrow, ${order.deliveryWindow}';
    return '${shortDate(date)}, ${order.deliveryWindow}';
  }

  @override
  Widget build(BuildContext context) {
    if (order.status == OrderStatus.cancelled) {
      return const _Card(
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: SellerColors.softError,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: EdgeInsets.all(Spacing.two),
                  child: Icon(
                    Icons.close_rounded,
                    size: 22,
                    color: SellerColors.error,
                  ),
                ),
              ),
              SizedBox(width: Spacing.three),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Order cancelled', style: _cardTitle),
                    SizedBox(height: Spacing.one),
                    Text(
                      'This order was cancelled.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: SellerColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }
    final current = _steps.indexWhere((s) => s.$1 == order.status);
    final placed = order.placedAt;
    // "Order placed" and "Delivered" are moments, not steps in progress:
    // once reached they are done.
    final steps = [
      for (final (i, (status, _)) in _steps.indexed)
        i < current ||
                (i == current &&
                    (status == OrderStatus.placed ||
                        status == OrderStatus.delivered))
            ? _Step.done
            : i == current
            ? _Step.now
            : _Step.todo,
    ];
    final next = steps.contains(_Step.now) ? -1 : steps.indexOf(_Step.todo);
    return _Card(
      children: [
        const Text('Delivery progress', style: _cardTitle),
        for (final (i, (status, label)) in _steps.indexed) ...[
          const SizedBox(height: 14),
          _StepRow(
            label: label,
            step: steps[i],
            trailing: switch (status) {
              OrderStatus.placed when placed != null =>
                '${placed.hour.toString().padLeft(2, '0')}:'
                    '${placed.minute.toString().padLeft(2, '0')}',
              OrderStatus.delivered when steps[i] != _Step.done => _arrives(),
              _ when steps[i] == _Step.now => 'Now',
              _ when i == next || (next == -1 && i == current + 1) => 'Next',
              _ => '',
            },
          ),
        ],
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.label,
    required this.step,
    required this.trailing,
  });

  final String label;
  final _Step step;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: switch (step) {
        _Step.done => '$label, done',
        _Step.now => '$label, now',
        _Step.todo => '$label, not yet',
      },
      excludeSemantics: true,
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: switch (step) {
                _Step.done => SellerColors.primary,
                _Step.now => SellerColors.accent,
                _Step.todo => SellerColors.neutral,
              },
              borderRadius: BorderRadius.circular(14),
            ),
            child: step == _Step.done
                ? SvgPicture.asset(
                    'assets/icons/orders_step_check.svg',
                    width: 16,
                    height: 16,
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: step == _Step.now
                  ? const TextStyle(
                      fontSize: 14,
                      height: 20 / 14,
                      fontWeight: FontWeight.w600,
                      color: SellerColors.text,
                    )
                  : TextStyle(
                      fontSize: 15,
                      height: 22 / 15,
                      color: step == _Step.done
                          ? SellerColors.text
                          : SellerColors.muted,
                    ),
            ),
          ),
          if (trailing.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              trailing,
              style: const TextStyle(
                fontSize: 13,
                height: 18 / 13,
                color: SellerColors.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Products extends StatelessWidget {
  const _Products({required this.order});

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    return _Card(
      children: [
        const Text('Products', style: _cardTitle),
        for (final line in order.lines) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              OrderThumb(line: line, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.name,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 20 / 14,
                        fontWeight: FontWeight.w600,
                        color: SellerColors.text,
                      ),
                    ),
                    Text(
                      [line.amount, ?line.farm].join(', '),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 18 / 13,
                        color: SellerColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                dollars(line.lineTotal),
                style: const TextStyle(
                  fontSize: 14,
                  height: 20 / 14,
                  fontWeight: FontWeight.w600,
                  color: SellerColors.text,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        const Divider(height: 1, thickness: 1, color: SellerColors.border),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Delivery',
                style: TextStyle(
                  fontSize: 13,
                  height: 18 / 13,
                  color: SellerColors.muted,
                ),
              ),
            ),
            Text(
              order.deliveryFee == 0 ? 'Free' : dollars(order.deliveryFee),
              style: const TextStyle(
                fontSize: 14,
                height: 20 / 14,
                fontWeight: FontWeight.w600,
                color: SellerColors.text,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Total',
                style: TextStyle(
                  fontSize: 18,
                  height: 24 / 18,
                  fontWeight: FontWeight.w700,
                  color: SellerColors.text,
                ),
              ),
            ),
            Text(
              dollars(order.total),
              style: const TextStyle(
                fontSize: 22,
                height: 28 / 22,
                fontWeight: FontWeight.w700,
                color: SellerColors.secondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: SvgPicture.asset(
        'assets/icons/$icon.svg',
        width: 18,
        height: 18,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      ),
      label: Text(label, textAlign: TextAlign.center),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        backgroundColor: Brand.card,
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.three,
          vertical: Spacing.two,
        ),
        side: const BorderSide(color: SellerColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: Fonts.inter,
          fontSize: 14,
          height: 1.4,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
