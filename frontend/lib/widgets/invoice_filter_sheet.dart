import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../data/invoice.dart';
import '../screens/orders_screen.dart' show orderDate;
import '../theme/brand.dart';
import 'invoice_widgets.dart';

/// Figma "Filter sheet": status, dates and payment method. Closes with the
/// new [InvoiceFilter], or null when it is dismissed.
class InvoiceFilterSheet extends StatefulWidget {
  const InvoiceFilterSheet({
    super.key,
    required this.filter,
    required this.count,
  });

  final InvoiceFilter filter;

  /// How many invoices a filter would show.
  final int Function(InvoiceFilter) count;

  @override
  State<InvoiceFilterSheet> createState() => _InvoiceFilterSheetState();
}

class _InvoiceFilterSheetState extends State<InvoiceFilterSheet> {
  late InvoiceFilter _filter = widget.filter;

  void _set({
    InvoiceStatus? Function()? status,
    DateFilter? Function()? date,
    DateTime? from,
    DateTime? to,
    MethodFilter? Function()? method,
  }) => setState(
    () => _filter = InvoiceFilter(
      status: status == null ? _filter.status : status(),
      date: date == null ? _filter.date : date(),
      from: from ?? _filter.from,
      to: to ?? _filter.to,
      method: method == null ? _filter.method : method(),
    ),
  );

  /// Tapping the chosen date again removes it.
  void _chooseDate(DateFilter date) {
    final now = clock.now();
    _set(
      date: () => _filter.date == date ? null : date,
      from: _filter.from ?? DateTime(now.year, now.month),
      to: _filter.to ?? DateTime(now.year, now.month, now.day),
    );
  }

  Future<void> _pick({required bool from}) async {
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = await showDatePicker(
      context: context,
      initialDate: (from ? _filter.from : _filter.to) ?? today,
      firstDate: DateTime(2024),
      lastDate: today,
    );
    if (day == null || !mounted) return;
    // Keep the two days in order.
    if (from) {
      _set(from: day, to: day.isAfter(_filter.to ?? day) ? day : null);
    } else {
      _set(to: day, from: day.isBefore(_filter.from ?? day) ? day : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.count(_filter);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text('Filter invoices', style: InvoiceText.title),
        _Group('Payment status', [
          ChoicePill(
            label: 'All',
            selected: _filter.status == null,
            onTap: () => _set(status: () => null),
          ),
          for (final s in InvoiceStatus.values)
            ChoicePill(
              label: s.label,
              selected: _filter.status == s,
              onTap: () => _set(status: () => s),
            ),
        ]),
        _Group('Date', [
          for (final d in DateFilter.values)
            ChoicePill(
              label: d.label,
              selected: _filter.date == d,
              onTap: () => _chooseDate(d),
            ),
        ]),
        if (_filter.date == DateFilter.custom)
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: _DateField(
                  'From',
                  _filter.from!,
                  () => _pick(from: true),
                ),
              ),
              Expanded(
                child: _DateField('To', _filter.to!, () => _pick(from: false)),
              ),
            ],
          ),
        _Group('Payment method', [
          ChoicePill(
            label: 'Any',
            selected: _filter.method == null,
            onTap: () => _set(method: () => null),
          ),
          for (final m in MethodFilter.values)
            ChoicePill(
              label: m.label,
              selected: _filter.method == m,
              onTap: () => _set(method: () => m),
            ),
        ]),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: InvoiceButton(
                'Clear',
                onPressed: () =>
                    setState(() => _filter = const InvoiceFilter()),
              ),
            ),
            Expanded(
              child: InvoiceButton(
                count == 1 ? 'Show 1 invoice' : 'Show $count invoices',
                primary: true,
                onPressed: () => Navigator.of(context).pop(_filter),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.title, this.pills);

  final String title;
  final List<Widget> pills;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      Text(title, style: InvoiceText.label),
      Wrap(spacing: 8, runSpacing: 8, children: pills),
    ],
  );
}

class _DateField extends StatelessWidget {
  const _DateField(this.label, this.day, this.onTap);

  final String label;
  final DateTime day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$label, ${orderDate(day)}',
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(label, style: InvoiceText.caption),
        Material(
          color: Brand.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: SellerColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      orderDate(day),
                      style: InvoiceText.body.copyWith(
                        color: SellerColors.text,
                      ),
                    ),
                  ),
                  invoiceIcon('invoice_calendar'),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
