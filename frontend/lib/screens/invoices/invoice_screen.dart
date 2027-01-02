import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../data/invoice.dart';
import '../../data/invoice_pdf.dart';
import '../../data/order_api.dart';
import '../../theme/brand.dart';
import '../../widgets/customer_nav_bar.dart';
import '../../widgets/invoice_widgets.dart';
import '../../widgets/round_back_button.dart';
import '../../widgets/summary_card.dart' show dollars;
import '../orders_screen.dart' show OrderThumb, orderDate;

/// What to start once the invoice is open, for the buttons on other pages.
enum InvoiceAction { download, share }

/// Figma "Invoice": the document, with Download PDF, Print and Share.
class InvoiceScreen extends StatefulWidget {
  const InvoiceScreen({
    super.key,
    required this.invoice,
    this.afterPayment = false,
    this.action,
  });

  final Invoice invoice;

  /// Opened from "Payment Successful!", right after checkout.
  final bool afterPayment;
  final InvoiceAction? action;

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  late final List<_Part> _parts = _invoiceParts(widget.invoice);
  final _shareButton = GlobalKey();
  Uint8List? _pdf;

  /// Which button shows that it is working.
  String? _busy;

  String get _fileName => '${widget.invoice.number}.pdf';

  @override
  void initState() {
    super.initState();
    if (widget.action case final action?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start(action));
    }
  }

  Future<void> _start(InvoiceAction action) async {
    // The page first slides in and loads its icons.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    switch (action) {
      case InvoiceAction.download:
        await _download();
      case InvoiceAction.share:
        await _openShareSheet();
    }
  }

  Future<Uint8List> _makePdf() async {
    if (_pdf case final pdf?) return pdf;
    await precacheImage(const AssetImage(_crest), context);
    await WidgetsBinding.instance.endOfFrame;
    final parts = <InvoicePart>[];
    for (final part in _parts) {
      parts.add(
        await InvoicePart.capture(
          part.key.currentContext!.findRenderObject()! as RenderRepaintBoundary,
          gap: part.gap,
          divider: part.divider,
        ),
      );
    }
    return _pdf = await buildInvoicePdf(parts, title: widget.invoice.number!);
  }

  /// Makes the PDF and hands it to [use]; problems show as a message.
  Future<void> _run(
    String button,
    Future<void> Function(Uint8List pdf) use,
  ) async {
    if (_busy != null) return;
    setState(() => _busy = button);
    try {
      final pdf = await _makePdf();
      if (mounted) await use(pdf);
    } catch (e, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: e, stack: stack, library: 'invoice'),
      );
      if (mounted) {
        showInvoiceMessage(context, 'Could not make the PDF. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _download() => _run('Download', (pdf) async {
    final saved = await InvoiceFiles.save(pdf, _fileName);
    if (saved && mounted) showInvoiceMessage(context, '$_fileName saved.');
  });

  Future<void> _print() =>
      _run('Print', (pdf) => InvoiceFiles.print(pdf, _fileName));

  Future<void> _share() => _run('Share', (pdf) {
    // iPads point the share window at the button.
    final box = _shareButton.currentContext?.findRenderObject() as RenderBox?;
    return InvoiceFiles.share(
      pdf,
      _fileName,
      box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    );
  });

  Future<void> _openShareSheet() async {
    final chosen = await showInvoiceSheet<_ShareOption>(
      context,
      _ShareSheet(number: widget.invoice.number!),
    );
    if (!mounted) return;
    switch (chosen) {
      case _ShareOption.download:
        await _download();
      case _ShareOption.print:
        await _print();
      case _ShareOption.share:
        await _share();
      case _ShareOption.copy:
        await Clipboard.setData(ClipboardData(text: widget.invoice.number!));
        if (mounted) showInvoiceMessage(context, 'Invoice number copied.');
      case null:
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return InvoicePage(
      bottom: DecoratedBox(
        decoration: const BoxDecoration(
          color: Brand.cream,
          border: Border(top: BorderSide(color: SellerColors.border)),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 13, 20, math.max(bottom, 28)),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    flex: 170,
                    child: InvoiceButton(
                      'Download PDF',
                      primary: true,
                      icon: 'invoice_download_white',
                      loading: _busy == 'Download',
                      onPressed: _download,
                    ),
                  ),
                  Expanded(
                    flex: 102,
                    child: InvoiceButton(
                      'Print',
                      icon: 'invoice_print',
                      loading: _busy == 'Print',
                      onPressed: _print,
                    ),
                  ),
                  Expanded(
                    key: _shareButton,
                    flex: 102,
                    child: InvoiceButton(
                      'Share',
                      icon: 'invoice_share20',
                      loading: _busy == 'Share',
                      onPressed: _openShareSheet,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 13, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 18,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: RoundBackButton(label: 'Back'),
            ),
            InvoiceTitle(
              'Invoice',
              widget.afterPayment
                  ? 'Your payment is complete.'
                  : 'Saved in your invoice history.',
            ),
            InvoiceCard(
              // Each part brings its own side space.
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  for (final (i, part) in _parts.indexed) ...[
                    if (i > 0)
                      SizedBox(
                        height: part.gap,
                        child: part.divider
                            ? const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 16),
                                child: Center(child: invoiceDivider),
                              )
                            : null,
                      ),
                    RepaintBoundary(
                      key: part.key,
                      child: Container(
                        width: double.infinity,
                        color: Brand.card,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: part.child,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (widget.afterPayment)
              InvoiceButton(
                'Back to orders',
                onPressed: () => openTab(context, CustomerTab.orders),
              ),
          ],
        ),
      ),
    );
  }
}

const _crest = 'assets/images/home/crest.png';

/// The app shows riel at this rate; payments are in dollars.
const _rielPerDollar = 4100;

/// "32,800 KHR"
String _riel(double dollars) =>
    '${(dollars * _rielPerDollar).round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',')} KHR';

/// A piece of the document that the PDF never splits between two pages.
class _Part {
  _Part(this.child, {this.gap = 37, this.divider = true});

  final Widget child;
  final double gap;
  final bool divider;
  final GlobalKey key = GlobalKey();
}

List<_Part> _invoiceParts(Invoice i) {
  final order = i.order;
  final paidAt = i.paidAt;
  final date = i.date;
  final placed = order.placedAt;
  final products = [
    for (final (n, line) in order.lines.indexed) _ProductLine(n + 1, line),
  ];
  return [
    _Part(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            spacing: 10,
            children: [
              Image.asset(_crest, width: 44, height: 44),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FarmYerng',
                      style: InvoiceText.heading.copyWith(
                        color: SellerColors.greenText,
                      ),
                    ),
                    Text(
                      'Farm produce marketplace',
                      style: InvoiceText.caption,
                    ),
                  ],
                ),
              ),
              InvoiceBadge(i.status),
            ],
          ),
          Text('PAYMENT INVOICE', style: InvoiceText.title),
          InvoiceRow('Invoice number', i.number ?? ''),
          if (date != null) InvoiceRow('Invoice date', longDate(date)),
        ],
      ),
    ),
    _Part(
      _Section('BILL TO', [
        Text(i.customerName, style: InvoiceText.subhead),
        if (i.phone.isNotEmpty) InvoiceRow('Phone', spacedPhone(i.phone)),
        if (i.customerEmail?.isNotEmpty ?? false)
          InvoiceRow('Email', i.customerEmail!),
        InvoiceRow('Address', order.addressLine),
      ]),
    ),
    _Part(
      _Section('ORDER INFORMATION', [
        InvoiceRow('Order number', order.number),
        if (placed != null) InvoiceRow('Order date', orderDate(placed)),
        if (paidAt != null) InvoiceRow('Payment date', orderDate(paidAt)),
        if (i.transactionId != null)
          InvoiceRow('Transaction ID', i.transactionId!),
        InvoiceRow('Payment method', i.method),
        const InvoiceRow('Delivery method', 'Home delivery'),
      ]),
    ),
    _Part(_Section('PRODUCTS', gap: 12, [...products.take(1)])),
    for (final line in products.skip(1)) _Part(line, gap: 12, divider: false),
    _Part(
      _Section('PAYMENT SUMMARY', [
        InvoiceRow('Subtotal', dollars(i.subtotal)),
        InvoiceRow('Discount', dollars(0)),
        InvoiceRow('Delivery fee', dollars(order.deliveryFee)),
        InvoiceRow('Service fee', dollars(0)),
        InvoiceRow('Tax', dollars(0)),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: SellerColors.softGreen,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'TOTAL PAID',
                  style: InvoiceText.subhead.copyWith(
                    color: SellerColors.greenText,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    dollars(i.total),
                    style: InvoiceText.title.copyWith(
                      color: SellerColors.greenText,
                    ),
                  ),
                  Text(
                    _riel(i.total),
                    style: InvoiceText.caption.copyWith(
                      color: SellerColors.greenText,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Text(
          'Paid in USD. Riel shown at \$1 = 4,100 KHR.',
          style: InvoiceText.caption,
        ),
      ]),
    ),
    _Part(
      _Section('PAYMENT INFORMATION', [
        InvoiceRow('Payment method', i.method),
        if (i.transactionId != null) InvoiceRow('Reference', i.transactionId!),
        InvoiceRow('Provider', i.provider ?? 'Cash on delivery'),
        if (paidAt != null) ...[
          InvoiceRow('Payment date', orderDate(paidAt)),
          InvoiceRow('Payment time', clockTime(paidAt)),
        ],
        InvoiceRow('Confirmation', switch (i.provider) {
          null => 'Confirmed by FarmYerng',
          'Test payment' => 'Test only, no money was paid',
          final provider => 'Confirmed by $provider',
        }),
      ]),
    ),
    _Part(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Text(
            'Thank you for shopping with FarmYerng!',
            textAlign: TextAlign.center,
            style: InvoiceText.label.copyWith(color: SellerColors.greenText),
          ),
          Text(
            'This is a computer-generated payment receipt.',
            textAlign: TextAlign.center,
            style: InvoiceText.caption,
          ),
        ],
      ),
    ),
  ];
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children, {this.gap = 8});

  final String title;
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: gap,
    children: [
      Text(title, style: InvoiceText.micro),
      ...children,
    ],
  );
}

class _ProductLine extends StatelessWidget {
  const _ProductLine(this.number, this.line);

  final int number;
  final OrderLine line;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      Text('$number', style: InvoiceText.caption),
      OrderThumb(line: line, size: 48, radius: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 1,
          children: [
            Text(line.name, style: InvoiceText.label),
            if (line.farm != null) Text(line.farm!, style: InvoiceText.caption),
            Text(
              '${line.amount} × ${dollars(line.unitPrice)}',
              style: InvoiceText.caption,
            ),
          ],
        ),
      ),
      Text(dollars(line.lineTotal), style: InvoiceText.label),
    ],
  );
}

enum _ShareOption {
  download('invoice_download20', 'Download PDF'),
  print('invoice_print', 'Print invoice'),
  share('invoice_telegram', 'Share via Telegram, email…'),
  copy('invoice_copy', 'Copy invoice number');

  const _ShareOption(this.icon, this.label);

  final String icon;
  final String label;
}

/// Figma "Download and share". Closes with the chosen [_ShareOption].
class _ShareSheet extends StatelessWidget {
  const _ShareSheet({required this.number});

  final String number;

  @override
  Widget build(BuildContext context) {
    void choose(_ShareOption? o) => Navigator.of(context).pop(o);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Download and share', style: InvoiceText.title),
            ),
            Semantics(
              button: true,
              label: 'Close',
              excludeSemantics: true,
              child: Material(
                color: Brand.cream,
                shape: const CircleBorder(
                  side: BorderSide(color: SellerColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => choose(null),
                  child: SizedBox.square(
                    dimension: 40,
                    child: Center(child: invoiceIcon('invoice_close', 18)),
                  ),
                ),
              ),
            ),
          ],
        ),
        Semantics(
          button: true,
          label: 'Copy $number',
          excludeSemantics: true,
          child: Material(
            color: Brand.cream,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: SellerColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => choose(_ShareOption.copy),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Flexible(child: Text(number, style: InvoiceText.label)),
                    invoiceIcon('invoice_copy16'),
                  ],
                ),
              ),
            ),
          ),
        ),
        Column(
          spacing: 2,
          children: [
            for (final option in _ShareOption.values)
              Semantics(
                button: true,
                child: InkWell(
                  onTap: () => choose(option),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Row(
                      spacing: 12,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: SellerColors.softGreen,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: invoiceIcon(option.icon),
                        ),
                        Expanded(
                          child: Text(option.label, style: InvoiceText.subhead),
                        ),
                        invoiceIcon('seller_chevron'),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
