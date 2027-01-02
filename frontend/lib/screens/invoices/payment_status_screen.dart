import 'package:flutter/material.dart';

import '../../data/auth_session.dart';
import '../../data/cart.dart';
import '../../data/catalog_api.dart';
import '../../data/farmer_api.dart' show FormApiException;
import '../../data/invoice.dart';
import '../../data/order_api.dart';
import '../../data/payway_api.dart';
import '../../theme/brand.dart';
import '../../widgets/customer_nav_bar.dart';
import '../../widgets/invoice_widgets.dart';
import '../../widgets/round_back_button.dart';
import '../../widgets/summary_card.dart' show dollars;
import '../orders_screen.dart' show orderDate;
import 'invoice_screen.dart';

/// Figma "Payment status": what happened to a payment and what to do next.
class PaymentStatusScreen extends StatefulWidget {
  const PaymentStatusScreen({super.key, required this.invoice});

  final Invoice invoice;

  /// Where "Try payment again" finds the products; tests replace it.
  static CatalogApi Function() catalog = CatalogApi.new;

  @override
  State<PaymentStatusScreen> createState() => _PaymentStatusScreenState();
}

class _PaymentStatusScreenState extends State<PaymentStatusScreen> {
  late Invoice _invoice = widget.invoice;
  bool _busy = false;

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
    } on FormApiException catch (e) {
      if (mounted) showInvoiceMessage(context, e.message);
    } on ApiException catch (e) {
      if (mounted) showInvoiceMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Asks the bank again, then shows what the server now knows.
  Future<void> _refresh() => _run(() async {
    final token = AuthSession.instance.token;
    if (token == null) return;
    if (_invoice.paymentId case final id?) await PaywayApi.instance.check(id);
    final fresh = await OrderApi.instance.invoice(token, _invoice.order.id);
    if (!mounted) return;
    final changed = fresh.status != _invoice.status;
    setState(() => _invoice = fresh);
    if (changed) {
      OrderApi.ordersChanged.value++;
    } else {
      showInvoiceMessage(context, 'The payment is not confirmed yet.');
    }
  });

  /// The old order is closed, so its products go back into the cart.
  Future<void> _tryAgain() => _run(() async {
    final lines = _invoice.order.lines;
    final products = await PaymentStatusScreen.catalog().fetchProductsById([
      for (final l in lines) ?l.productId,
    ]);
    if (!mounted) return;
    if (products.isEmpty) {
      showInvoiceMessage(context, 'These products are no longer for sale.');
      return;
    }
    final cart = CartStore.instance;
    for (final product in products) {
      if (cart.quantityOf(product.id) > 0) continue;
      final line = lines.firstWhere((l) => l.productId == product.id);
      cart.add(product, quantity: line.quantity.ceil());
    }
    if (products.length < lines.length) {
      showInvoiceMessage(
        context,
        'Some products are no longer for sale. The others are in your cart.',
      );
    }
    openTab(context, CustomerTab.cart);
  });

  void _openInvoice([InvoiceAction? action]) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => InvoiceScreen(invoice: _invoice, action: action),
    ),
  );

  void _back() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final i = _invoice;
    final cash = i.isCash;
    final placed = i.order.placedAt;
    final paidAt = i.paidAt;
    final amount = dollars(i.total);

    final (icon, size, fill, title, text) = switch (i.status) {
      InvoiceStatus.paid => (
        'invoice_status_paid',
        null,
        SellerColors.softGreen,
        'Payment complete',
        'Your invoice is ready to view and download.',
      ),
      InvoiceStatus.pending when cash => (
        'invoice_status_pending',
        null,
        SellerColors.softOrange,
        'Pay on delivery',
        'Pay $amount in cash when your order arrives.',
      ),
      InvoiceStatus.pending => (
        'invoice_status_pending',
        null,
        SellerColors.softOrange,
        'Waiting for confirmation',
        "We're waiting for your payment provider to confirm this payment.",
      ),
      InvoiceStatus.failed => (
        'invoice_status_failed',
        null,
        SellerColors.softError,
        "Payment didn't go through",
        'Check the reason below, then try again or choose another way to pay.',
      ),
      InvoiceStatus.refunded => (
        'notif_refund',
        44.0,
        SellerColors.neutral,
        'Payment refunded',
        'The refund was sent back to the way you paid.',
      ),
    };
    final order = InvoiceRow('Order number', i.order.number);
    final method = InvoiceRow('Payment method', i.method);
    final number = InvoiceRow('Invoice number', i.number ?? '');
    final (List<Widget> rows, String? note) = switch (i.status) {
      InvoiceStatus.paid => (
        [
          order,
          number,
          method,
          if (paidAt != null) InvoiceRow('Payment date', orderDate(paidAt)),
          InvoiceRow('Amount', amount),
        ],
        null,
      ),
      InvoiceStatus.pending => (
        [
          order,
          method,
          if (placed != null)
            InvoiceRow(
              cash ? 'Ordered' : 'Started',
              '${orderDate(placed)}, ${clockTime(placed)}',
            ),
          InvoiceRow('Amount', amount),
        ],
        cash
            ? 'Your invoice will be created after you pay.'
            : 'Your invoice will be created after the payment is confirmed.',
      ),
      InvoiceStatus.failed => (
        [
          order,
          method,
          InvoiceRow('Reason', switch (i.order.paymentStatus) {
            'expired' => 'Time to pay ran out',
            'failed' => 'Payment was not completed',
            _ => 'Order was cancelled',
          }),
          if (placed != null)
            InvoiceRow(
              'Tried on',
              '${orderDate(placed)}, ${clockTime(placed)}',
            ),
          InvoiceRow('Amount', amount),
        ],
        'No invoice was created for this payment.',
      ),
      InvoiceStatus.refunded => (
        [order, number, method, InvoiceRow('Amount paid', amount)],
        null,
      ),
    };
    final back = InvoiceButton('Back to history', onPressed: _back);
    final buttons = switch (i.status) {
      InvoiceStatus.paid => [
        InvoiceButton('View invoice', primary: true, onPressed: _openInvoice),
        InvoiceButton(
          'Download PDF',
          onPressed: () => _openInvoice(InvoiceAction.download),
        ),
      ],
      InvoiceStatus.pending => [
        if (!cash)
          InvoiceButton(
            'Refresh status',
            primary: true,
            icon: 'invoice_refresh',
            loading: _busy,
            onPressed: _refresh,
          ),
        back,
      ],
      InvoiceStatus.failed => [
        InvoiceButton(
          'Try payment again',
          primary: true,
          loading: _busy,
          onPressed: _tryAgain,
        ),
        back,
      ],
      InvoiceStatus.refunded => [
        InvoiceButton('Back to history', primary: true, onPressed: _back),
      ],
    };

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
          const SizedBox(height: 26),
          InvoiceStatusHeading(
            icon: icon,
            iconSize: size,
            fill: fill,
            title: title,
            text: text,
          ),
          const SizedBox(height: 20),
          InvoiceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                InvoiceRow.widget('Payment status', InvoiceBadge(i.status)),
                invoiceDivider,
                ...rows,
                if (note != null) ...[
                  invoiceDivider,
                  Text(note, style: InvoiceText.caption),
                ],
              ],
            ),
          ),
          for (final button in buttons) ...[const SizedBox(height: 16), button],
        ],
      ),
    );
  }
}

/// The 88px tile, a title and a line, all centred.
class InvoiceStatusHeading extends StatelessWidget {
  const InvoiceStatusHeading({
    super.key,
    required this.icon,
    required this.fill,
    required this.title,
    required this.text,
    this.iconSize,
  });

  final String icon;
  final double? iconSize;
  final Color fill;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      Container(
        width: 88,
        height: 88,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(24),
        ),
        child: invoiceIcon(icon, iconSize),
      ),
      Semantics(
        header: true,
        liveRegion: true,
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: InvoiceText.display,
        ),
      ),
      Text(text, textAlign: TextAlign.center, style: InvoiceText.body),
    ],
  );
}
