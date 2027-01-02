import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../../data/auth_session.dart';
import '../../data/farmer_api.dart' show FormApiException;
import '../../data/invoice.dart';
import '../../data/order_api.dart';
import '../../theme/brand.dart';
import '../../widgets/customer_nav_bar.dart';
import '../../widgets/invoice_filter_sheet.dart';
import '../../widgets/invoice_widgets.dart';
import '../../widgets/message_card.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/summary_card.dart' show dollars;
import '../orders_screen.dart' show OrderThumb, orderDate;
import 'invoice_screen.dart';
import 'payment_status_screen.dart';
import 'payment_summary_screen.dart';

/// Figma "Invoice History": every payment with search and filters.
class InvoiceHistoryScreen extends StatefulWidget {
  const InvoiceHistoryScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const InvoiceHistoryScreen()));

  @override
  State<InvoiceHistoryScreen> createState() => _InvoiceHistoryScreenState();
}

class _InvoiceHistoryScreenState extends State<InvoiceHistoryScreen> {
  final _search = TextEditingController();
  InvoiceFilter _filter = const InvoiceFilter();
  List<Invoice>? _invoices;
  String? _error;

  /// Counts the loads, so that an older answer never replaces a newer one.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    OrderApi.ordersChanged.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    OrderApi.ordersChanged.removeListener(_load);
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = AuthSession.instance.token;
    if (token == null) {
      setState(() => _error = 'Please sign in to see your invoices.');
      return;
    }
    final request = ++_request;
    if (_error != null) setState(() => _error = null);
    try {
      final invoices = await OrderApi.instance.invoices(token);
      if (mounted && request == _request) setState(() => _invoices = invoices);
    } on FormApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = e.message);
      if (_invoices != null) showInvoiceMessage(context, e.message);
    }
  }

  List<Invoice> _shown(InvoiceFilter filter) {
    final now = clock.now();
    return [
      for (final i in _invoices ?? const <Invoice>[])
        if (filter.matches(i, now: now, search: _search.text)) i,
    ];
  }

  Future<void> _openFilters() async {
    FocusScope.of(context).unfocus();
    final filter = await showInvoiceSheet<InvoiceFilter>(
      context,
      InvoiceFilterSheet(filter: _filter, count: (f) => _shown(f).length),
    );
    if (filter != null && mounted) setState(() => _filter = filter);
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  void _view(Invoice i) => _push(
    i.status == InvoiceStatus.paid
        ? InvoiceScreen(invoice: i)
        : PaymentStatusScreen(invoice: i),
  );

  @override
  Widget build(BuildContext context) {
    final invoices = _invoices;
    final shown = _shown(_filter);
    final year = clock.now().year;
    return InvoicePage(
      extendBody: true,
      bottom: CustomerNavBar(
        selected: CustomerTab.profile,
        onSelect: (tab) => openTab(context, tab),
      ),
      child: Builder(
        builder: (context) => RefreshIndicator(
          color: SellerColors.primary,
          onRefresh: _load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 13, 20, 14),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      const InvoiceTitle(
                        'Invoice History',
                        'View and manage your previous payment invoices.',
                      ),
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: _SearchBox(
                              controller: _search,
                              onChanged: () => setState(() {}),
                            ),
                          ),
                          _FilterButton(
                            active: _filter.hasSheetFilters,
                            onTap: _openFilters,
                          ),
                        ],
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: Row(
                          spacing: 8,
                          children: [
                            for (final s in [null, ...InvoiceStatus.values])
                              ChoicePill(
                                label: s?.label ?? 'All',
                                padding: 11,
                                selected: _filter.status == s,
                                onTap: () => setState(
                                  () => _filter = _filter.withStatus(s),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (invoices != null && invoices.isNotEmpty)
                        _SummaryLink(
                          paid: invoices
                              .where(
                                (i) =>
                                    i.status == InvoiceStatus.paid &&
                                    i.date?.year == year,
                              )
                              .fold(0, (sum, i) => sum + i.total),
                          onTap: () =>
                              _push(PaymentSummaryScreen(invoices: invoices)),
                        ),
                      if (invoices == null && _error != null)
                        MessageCard(
                          emoji: '📡',
                          title: 'Could not load your invoices',
                          text: _error!,
                          action: 'Try again',
                          onAction: _load,
                        )
                      else if (invoices == null)
                        const _HistorySkeleton()
                      else if (invoices.isEmpty)
                        MessageCard(
                          emoji: '🧾',
                          title: 'No invoices yet',
                          text: 'Your payments show here after checkout.',
                          action: 'Browse fresh picks',
                          onAction: () => openTab(context, CustomerTab.home),
                        )
                      else if (shown.isEmpty)
                        MessageCard(
                          emoji: '🔎',
                          title: 'Nothing matches',
                          text: 'Try other words or fewer filters.',
                          action: 'Clear filters',
                          onAction: () => setState(() {
                            _search.clear();
                            _filter = const InvoiceFilter();
                          }),
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverList.separated(
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, i) => _HistoryCard(
                    invoice: shown[i],
                    onView: () => _view(shown[i]),
                    onPdf: () => _push(
                      InvoiceScreen(
                        invoice: shown[i],
                        action: InvoiceAction.download,
                      ),
                    ),
                    onShare: () => _push(
                      InvoiceScreen(
                        invoice: shown[i],
                        action: InvoiceAction.share,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      textInputAction: TextInputAction.search,
      style: InvoiceText.body.copyWith(color: SellerColors.text),
      decoration: InputDecoration(
        hintText: 'Invoice, order or product',
        hintMaxLines: 1,
        hintStyle: InvoiceText.body,
        prefixIcon: Padding(
          padding: const EdgeInsets.fromLTRB(15, 0, 10, 0),
          child: invoiceIcon('products_search'),
        ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  controller.clear();
                  onChanged();
                },
                icon: const Icon(
                  Icons.close,
                  size: 18,
                  color: SellerColors.muted,
                ),
              ),
        filled: true,
        fillColor: Brand.card,
        isDense: true,
        contentPadding: const EdgeInsets.fromLTRB(0, 15, 12, 15),
        enabledBorder: border(SellerColors.border),
        focusedBorder: border(SellerColors.secondary),
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.active, required this.onTap});

  /// Dates or a payment method are chosen in the sheet.
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: active ? 'Filters, on' : 'Filters',
    excludeSemantics: true,
    child: Material(
      color: active ? SellerColors.softGreen : Brand.card,
      shape: CircleBorder(
        side: BorderSide(
          color: active ? SellerColors.primary : SellerColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: 48,
          child: Center(child: invoiceIcon('invoice_filter')),
        ),
      ),
    ),
  );
}

class _SummaryLink extends StatelessWidget {
  const _SummaryLink({required this.paid, required this.onTap});

  final double paid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: SellerColors.softGreen,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            spacing: 12,
            children: [
              invoiceIcon('invoice_chart'),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Paid this year',
                      style: InvoiceText.caption.copyWith(
                        color: SellerColors.greenText,
                      ),
                    ),
                    Text(
                      dollars(paid),
                      style: InvoiceText.heading.copyWith(
                        color: SellerColors.greenText,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Text(
                  'See summary',
                  textAlign: TextAlign.end,
                  style: InvoiceText.label.copyWith(
                    color: SellerColors.greenText,
                  ),
                ),
              ),
              invoiceIcon('orders_chevron'),
            ],
          ),
        ),
      ),
    ),
  );
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.invoice,
    required this.onView,
    required this.onPdf,
    required this.onShare,
  });

  final Invoice invoice;
  final VoidCallback onView;
  final VoidCallback onPdf;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final i = invoice;
    final lines = i.order.lines;
    final date = i.date;
    return InvoiceCard(
      child: Column(
        spacing: 12,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 1,
                  children: [
                    Text(
                      i.number ??
                          (i.status == InvoiceStatus.pending
                              ? 'No invoice yet'
                              : 'No invoice'),
                      style: InvoiceText.label,
                    ),
                    Text(i.order.number, style: InvoiceText.caption),
                  ],
                ),
              ),
              InvoiceBadge(i.status),
            ],
          ),
          invoiceDivider,
          Row(
            spacing: 12,
            children: [
              OrderThumb(line: lines.firstOrNull, size: 60),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      i.order.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: InvoiceText.subhead,
                    ),
                    Text(
                      lines.length == 1
                          ? '1 product'
                          : '${lines.length} products',
                      style: InvoiceText.caption,
                    ),
                    Text(
                      [if (date != null) orderDate(date), i.method].join(', '),
                      style: InvoiceText.caption,
                    ),
                  ],
                ),
              ),
              Text(
                dollars(i.total),
                style: InvoiceText.heading.copyWith(
                  color: SellerColors.secondary,
                ),
              ),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              _CardButton(
                'invoice_view',
                i.number == null ? 'View status' : 'View',
                onView,
              ),
              if (i.number != null) ...[
                _CardButton('invoice_download', 'PDF', onPdf),
                _CardButton('invoice_share', 'Share', onShare),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CardButton extends StatelessWidget {
  const _CardButton(this.icon, this.label, this.onTap);

  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      button: true,
      child: Material(
        color: Brand.cream,
        shape: const StadiumBorder(
          side: BorderSide(color: SellerColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                spacing: 6,
                children: [
                  invoiceIcon(icon),
                  Text(label, style: InvoiceText.micro),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _HistorySkeleton extends StatelessWidget {
  const _HistorySkeleton();

  @override
  Widget build(BuildContext context) => Skeleton(
    label: 'Loading your invoices',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        const Bone(height: 70, radius: 17),
        for (var i = 0; i < 3; i++)
          const SkeletonCard(
            radius: 17,
            child: Column(
              spacing: 14,
              children: [
                Row(
                  children: [
                    Expanded(child: SkeletonLines([0.7, 0.6])),
                    Bone(width: 72, height: 26, radius: 13),
                  ],
                ),
                Row(
                  spacing: 12,
                  children: [
                    Bone(width: 60, height: 60, radius: 12),
                    Expanded(child: SkeletonLines([0.8, 0.4, 0.6])),
                  ],
                ),
                Bone(height: 44, radius: 22),
              ],
            ),
          ),
      ],
    ),
  );
}
