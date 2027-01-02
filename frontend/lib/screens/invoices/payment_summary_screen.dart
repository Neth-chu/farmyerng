import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../../data/invoice.dart';
import '../../theme/brand.dart';
import '../../widgets/invoice_widgets.dart';
import '../../widgets/round_back_button.dart';
import '../../widgets/summary_card.dart' show dollars;

/// Figma "Payment summary": totals, a chart and the spending per category
/// for this week, this month or the last six months.
class PaymentSummaryScreen extends StatefulWidget {
  const PaymentSummaryScreen({super.key, required this.invoices});

  final List<Invoice> invoices;

  @override
  State<PaymentSummaryScreen> createState() => _PaymentSummaryScreenState();
}

class _PaymentSummaryScreenState extends State<PaymentSummaryScreen> {
  SummaryPeriod _period = SummaryPeriod.yearly;
  final DateTime _now = clock.now();

  @override
  Widget build(BuildContext context) {
    final s = PaymentSummary(widget.invoices, _period, _now);
    final pending = s.count(InvoiceStatus.pending);
    final refunded = s.count(InvoiceStatus.refunded);
    String payments(int n) => n == 1 ? '1 payment' : '$n payments';
    final most = s.categories.values.fold(0.0, (a, b) => a > b ? a : b);

    return InvoicePage(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          13,
          20,
          30 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: RoundBackButton(label: 'Back to invoice history'),
          ),
          const SizedBox(height: 14),
          InvoiceTitle('Payment summary', s.range),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in SummaryPeriod.values)
                ChoicePill(
                  label: p.label,
                  selected: p == _period,
                  onTap: () => setState(() => _period = p),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _Pair(
            _Stat(
              'Total paid',
              dollars(s.total(InvoiceStatus.paid)),
              'Refunds not included',
            ),
            _Stat('Transactions', '${s.invoices.length}', 'All payments'),
          ),
          const SizedBox(height: 14),
          _Pair(
            _Stat(
              'Pending',
              dollars(s.total(InvoiceStatus.pending)),
              pending == 0 ? 'Nothing pending' : payments(pending),
            ),
            _Stat(
              'Refunded',
              dollars(s.total(InvoiceStatus.refunded)),
              refunded == 0 ? 'No refunds' : payments(refunded),
            ),
          ),
          const SizedBox(height: 14),
          _ChartCard(title: _period.chartTitle, bars: s.bars),
          const SizedBox(height: 14),
          _ListCard('Payment history', [
            for (final status in InvoiceStatus.values)
              _Measure(
                label: Align(
                  alignment: Alignment.centerLeft,
                  child: InvoiceBadge(status),
                ),
                value: '${s.count(status)}',
                share: s.invoices.isEmpty
                    ? 0
                    : s.count(status) / s.invoices.length,
              ),
          ]),
          if (s.categories.isNotEmpty) ...[
            const SizedBox(height: 14),
            _ListCard('Spending by category', [
              for (final MapEntry(key: name, value: amount)
                  in s.categories.entries)
                _Measure(
                  label: Text(name, style: InvoiceText.label),
                  value: dollars(amount),
                  share: most == 0 ? 0 : amount / most,
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

class _Pair extends StatelessWidget {
  const _Pair(this.left, this.right);

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Expanded(child: left),
        Expanded(child: right),
      ],
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.note);

  final String label;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) => InvoiceCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(label, style: InvoiceText.caption),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: InvoiceText.title),
        ),
        Text(note, style: InvoiceText.caption),
      ],
    ),
  );
}

/// One bar per day, week or month; empty ones are a thin grey line.
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.bars});

  final String title;
  final List<(String, double)> bars;

  /// "$8", "$4.20"
  static String _short(double v) =>
      v == v.roundToDouble() ? '\$${v.toInt()}' : dollars(v);

  @override
  Widget build(BuildContext context) {
    final most = bars.fold(0.0, (a, b) => a > b.$2 ? a : b.$2);
    Widget fit(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, style: style),
    );
    return InvoiceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Text(title, style: InvoiceText.heading),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 10,
            children: [
              for (final (label, value) in bars)
                Expanded(
                  child: Semantics(
                    label: '$label, ${dollars(value)}',
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 6,
                      children: [
                        fit(
                          _short(value),
                          InvoiceText.micro.copyWith(color: SellerColors.text),
                        ),
                        Container(
                          height: value <= 0
                              ? 3
                              : (118 * value / most).clamp(3, 118),
                          decoration: BoxDecoration(
                            color: value <= 0
                                ? SellerColors.neutral
                                : SellerColors.secondary,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ),
                        fit(label, InvoiceText.caption),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => InvoiceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(title, style: InvoiceText.heading),
        ...children,
      ],
    ),
  );
}

/// A label and value over a bar that is [share] full.
class _Measure extends StatelessWidget {
  const _Measure({
    required this.label,
    required this.value,
    required this.share,
  });

  final Widget label;
  final String value;
  final double share;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 6,
    children: [
      Row(
        spacing: 12,
        children: [
          Expanded(child: label),
          Text(value, style: InvoiceText.label),
        ],
      ),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Container(
          height: 8,
          color: SellerColors.neutral,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: share.clamp(0, 1),
            heightFactor: 1,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: SellerColors.secondary,
                borderRadius: BorderRadius.all(Radius.circular(4)),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
