import 'order_api.dart';

/// How a payment stands, in the words of the invoice screens.
enum InvoiceStatus {
  paid('Paid'),
  pending('Pending'),
  failed('Failed'),
  refunded('Refunded');

  const InvoiceStatus(this.label);

  final String label;

  static InvoiceStatus parse(Object? code) =>
      values.where((s) => s.name == code).firstOrNull ?? pending;
}

/// An order seen as a payment (InvoiceResource). Only paid and refunded
/// orders have a [number].
class Invoice {
  const Invoice({
    required this.order,
    required this.status,
    required this.customerName,
    required this.phone,
    required this.subtotal,
    this.number,
    this.customerEmail,
    this.paidAt,
    this.paymentId,
    this.transactionId,
    this.provider,
  });

  factory Invoice.fromJson(Map<String, dynamic> json) {
    Map<dynamic, dynamic> map(String key) =>
        json[key] is Map ? json[key] as Map : const {};
    final invoice = map('invoice');
    final customer = map('customer');
    return Invoice(
      order: CustomerOrder.fromJson(json),
      status: InvoiceStatus.parse(invoice['status']),
      number: invoice['number'] as String?,
      paidAt: DateTime.tryParse('${invoice['paid_at']}')?.toLocal(),
      paymentId: invoice['payment_id'] as int?,
      transactionId: invoice['transaction_id'] as String?,
      provider: switch (invoice['provider']) {
        'payway' => 'ABA PayWay',
        'bakong' => 'Bakong',
        'test' => 'Test payment',
        _ => null,
      },
      customerName: '${customer['name'] ?? ''}',
      customerEmail: customer['email'] as String?,
      phone: '${map('address')['phone'] ?? ''}',
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
    );
  }

  final CustomerOrder order;
  final InvoiceStatus status;

  /// INV-20261219-001
  final String? number;
  final String customerName;
  final String? customerEmail;
  final String phone;
  final double subtotal;
  final DateTime? paidAt;

  /// For PaywayApi.check; null for cash.
  final int? paymentId;
  final String? transactionId;

  /// Who took the money, e.g. "ABA PayWay"; null for cash.
  final String? provider;

  bool get isCash => order.paymentMethod == PaymentMethod.cash;
  double get total => order.total;

  /// When it was paid, or ordered while it is not.
  DateTime? get date => paidAt ?? order.placedAt;

  /// "ABA KHQR", "Cash", "Card"
  String get method => switch (order.paymentMethod) {
    PaymentMethod.cash => 'Cash',
    PaymentMethod.card => 'Card',
    final m => m.label,
  };
}

/// The "Payment method" choices of the filter sheet.
enum MethodFilter {
  khqr('KHQR', {PaymentMethod.abaKhqr, PaymentMethod.bakongKhqr}),
  aba('ABA', {PaymentMethod.abaPay, PaymentMethod.abaKhqr}),
  cash('Cash', {PaymentMethod.cash}),
  other('Other', {
    PaymentMethod.card,
    PaymentMethod.alipay,
    PaymentMethod.wechat,
  });

  const MethodFilter(this.label, this.methods);

  final String label;
  final Set<PaymentMethod> methods;
}

enum DateFilter {
  today('Today'),
  last7('Last 7 days'),
  last30('Last 30 days'),
  thisMonth('This month'),
  custom('Custom dates');

  const DateFilter(this.label);

  final String label;
}

/// What Invoice History shows. Null means no limit.
class InvoiceFilter {
  const InvoiceFilter({
    this.status,
    this.date,
    this.from,
    this.to,
    this.method,
  });

  final InvoiceStatus? status;
  final DateFilter? date;

  /// First and last day, for [DateFilter.custom].
  final DateTime? from, to;
  final MethodFilter? method;

  /// The choices that only the filter sheet shows.
  bool get hasSheetFilters => date != null || method != null;

  InvoiceFilter withStatus(InvoiceStatus? status) => InvoiceFilter(
    status: status,
    date: date,
    from: from,
    to: to,
    method: method,
  );

  bool matches(Invoice i, {required DateTime now, String search = ''}) {
    if (status != null && i.status != status) return false;
    if (method != null && !method!.methods.contains(i.order.paymentMethod)) {
      return false;
    }
    final (first, last) = _days(now);
    if (first != null || last != null) {
      final at = i.date;
      if (at == null) return false;
      if (first != null && at.isBefore(first)) return false;
      if (last != null &&
          !at.isBefore(DateTime(last.year, last.month, last.day + 1))) {
        return false;
      }
    }
    final words = search.trim().toLowerCase();
    return words.isEmpty ||
        [
          i.number ?? '',
          i.order.number,
          for (final line in i.order.lines) line.name,
        ].any((text) => text.toLowerCase().contains(words));
  }

  (DateTime?, DateTime?) _days(DateTime now) => switch (date) {
    null => (null, null),
    DateFilter.today => (DateTime(now.year, now.month, now.day), null),
    DateFilter.last7 => (DateTime(now.year, now.month, now.day - 6), null),
    DateFilter.last30 => (DateTime(now.year, now.month, now.day - 29), null),
    DateFilter.thisMonth => (DateTime(now.year, now.month), null),
    DateFilter.custom => (from, to),
  };
}

enum SummaryPeriod {
  weekly('Weekly', 'Daily spending'),
  monthly('Monthly', 'Weekly spending'),
  yearly('Yearly', 'Monthly spending');

  const SummaryPeriod(this.label, this.chartTitle);

  final String label;
  final String chartTitle;
}

/// The totals on the Payment summary page for one [SummaryPeriod]: this week
/// from Sunday, this month, or the last six months.
class PaymentSummary {
  PaymentSummary(List<Invoice> all, this.period, this.now) {
    final (from, cuts) = switch (period) {
      SummaryPeriod.weekly => () {
        final sunday = DateTime(now.year, now.month, now.day - now.weekday % 7);
        return (
          sunday,
          [
            for (var i = 0; i < 7; i++)
              (
                const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][i],
                DateTime(sunday.year, sunday.month, sunday.day + i + 1),
              ),
          ],
        );
      }(),
      SummaryPeriod.monthly => () {
        final days = DateTime(now.year, now.month + 1, 0).day;
        return (
          DateTime(now.year, now.month),
          [
            for (var first = 1; first <= now.day; first += 7)
              () {
                var last = first + 6;
                if (last > days) last = days;
                if (last > now.day) last = now.day;
                return (
                  first == last ? '$first' : '$first–$last',
                  DateTime(now.year, now.month, last + 1),
                );
              }(),
          ],
        );
      }(),
      SummaryPeriod.yearly => (
        DateTime(now.year, now.month - 5),
        [
          for (var i = -5; i <= 0; i++)
            (
              _months[DateTime(now.year, now.month + i).month - 1].substring(
                0,
                3,
              ),
              DateTime(now.year, now.month + i + 1),
            ),
        ],
      ),
    };
    start = from;
    invoices = [
      for (final i in all)
        if (i.date case final at?
            when !at.isBefore(from) && at.isBefore(cuts.last.$2))
          i,
    ];
    var begin = from;
    for (final (label, end) in cuts) {
      bars.add((
        label,
        _sum(
          _with(
            InvoiceStatus.paid,
          ).where((i) => !i.date!.isBefore(begin) && i.date!.isBefore(end)),
        ),
      ));
      begin = end;
    }
    for (final invoice in _with(InvoiceStatus.paid)) {
      for (final line in invoice.order.lines) {
        final name = line.category ?? 'Other';
        categories[name] = (categories[name] ?? 0) + line.lineTotal;
      }
    }
    final delivery = _with(
      InvoiceStatus.paid,
    ).fold(0.0, (sum, i) => sum + i.order.deliveryFee);
    if (delivery > 0) categories['Delivery fees'] = delivery;
  }

  final SummaryPeriod period;
  final DateTime now;
  late final DateTime start;

  /// Every payment in the period.
  late final List<Invoice> invoices;

  /// Money paid per day, week or month.
  final List<(String, double)> bars = [];

  /// Money paid per product category, then the delivery fees.
  final Map<String, double> categories = {};

  Iterable<Invoice> _with(InvoiceStatus s) =>
      invoices.where((i) => i.status == s);

  static double _sum(Iterable<Invoice> list) =>
      list.fold(0, (sum, i) => sum + i.total);

  int count(InvoiceStatus s) => _with(s).length;
  double total(InvoiceStatus s) => _sum(_with(s));

  /// "13 to 19 December 2026", "July to December 2026"
  String get range {
    final sameYear = start.year == now.year;
    final month = _months[now.month - 1];
    if (period == SummaryPeriod.yearly) {
      final first = _months[start.month - 1];
      return '$first${sameYear ? '' : ' ${start.year}'} to $month ${now.year}';
    }
    final today = '${now.day} $month ${now.year}';
    if (start.month == now.month) {
      return start.day == now.day ? today : '${start.day} to $today';
    }
    return '${start.day} ${_months[start.month - 1]}'
        '${sameYear ? '' : ' ${start.year}'} to $today';
  }
}

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

/// "19 December 2026"
String longDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "11:44"
String clockTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// "+85512345678" → "+855 12 345 678"; other countries stay as they are.
String spacedPhone(String phone) => phone.replaceFirstMapped(
  RegExp(r'^\+855(\d{2})(\d{3})(\d{3,4})$'),
  (m) => '+855 ${m[1]} ${m[2]} ${m[3]}',
);
