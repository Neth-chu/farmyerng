import 'package:flutter/material.dart';

import '../../data/auth_session.dart';
import '../../data/farmer_api.dart' show FormApiException;
import '../../data/invoice.dart';
import '../../data/order_api.dart';
import '../../theme/brand.dart';
import '../../widgets/customer_nav_bar.dart';
import '../../widgets/invoice_widgets.dart';
import '../../widgets/round_back_button.dart';
import '../../widgets/summary_card.dart' show dollars;
import '../orders_screen.dart' show orderDate;
import 'invoice_screen.dart';
import 'payment_status_screen.dart' show InvoiceStatusHeading;

/// Figma "Payment success": after an online payment at checkout. The order
/// shows at once; the invoice details follow from the server.
class PaymentSuccessScreen extends StatefulWidget {
  const PaymentSuccessScreen({super.key, required this.order});

  final PlacedOrder order;

  @override
  State<PaymentSuccessScreen> createState() => _PaymentSuccessScreenState();
}

class _PaymentSuccessScreenState extends State<PaymentSuccessScreen> {
  Invoice? _invoice;
  Future<Invoice?>? _loading;

  /// The button that waits for the invoice.
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Null when it could not load.
  Future<Invoice?> _load() => _loading ??= () async {
    final token = AuthSession.instance.token;
    final id = widget.order.id;
    try {
      if (token == null || id == null) return null;
      final invoice = await OrderApi.instance.invoice(token, id);
      if (mounted) setState(() => _invoice = invoice);
      return invoice;
    } on FormApiException {
      return null;
    } finally {
      _loading = null;
    }
  }();

  Future<void> _open([InvoiceAction? action]) async {
    if (_opening) return;
    setState(() => _opening = true);
    final invoice = _invoice ?? await _load();
    if (!mounted) return;
    setState(() => _opening = false);
    if (invoice?.number == null) {
      showInvoiceMessage(
        context,
        'Could not open the invoice. Please try again.',
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InvoiceScreen(
          invoice: invoice!,
          afterPayment: true,
          action: action,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final invoice = _invoice;
    final paidAt = invoice?.paidAt;
    void home() => openTab(context, CustomerTab.home);
    return InvoicePage(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          13,
          20,
          30 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Row(
            children: [
              RoundBackButton(label: 'Back to home', onPressed: home),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    Image.asset(
                      'assets/images/home/crest.png',
                      width: 40,
                      height: 40,
                    ),
                    Flexible(
                      child: Text(
                        'FarmYerng',
                        style: InvoiceText.heading.copyWith(
                          color: SellerColors.greenText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Keeps the name in the middle.
              const SizedBox(width: 41),
            ],
          ),
          const SizedBox(height: 26),
          const InvoiceStatusHeading(
            icon: 'invoice_status_paid',
            fill: SellerColors.softGreen,
            title: 'Payment Successful!',
            text: 'Your payment has been completed successfully.',
          ),
          const SizedBox(height: 20),
          InvoiceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                InvoiceRow('Order number', order.number),
                if (invoice?.number case final number?)
                  InvoiceRow('Invoice number', number),
                if (invoice?.transactionId case final id?)
                  InvoiceRow('Transaction ID', id),
                if (paidAt != null) ...[
                  InvoiceRow('Payment date', orderDate(paidAt)),
                  InvoiceRow('Payment time', clockTime(paidAt)),
                ],
                InvoiceRow('Payment method', order.paymentMethod.label),
                const InvoiceRow.widget(
                  'Payment status',
                  InvoiceBadge(InvoiceStatus.paid),
                ),
                invoiceDivider,
                Row(
                  children: [
                    Expanded(
                      child: Text('Total paid', style: InvoiceText.heading),
                    ),
                    Text(
                      dollars(order.total),
                      style: InvoiceText.title.copyWith(
                        color: SellerColors.secondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          InvoiceButton(
            'View invoice',
            primary: true,
            loading: _opening,
            onPressed: _open,
          ),
          const SizedBox(height: 10),
          InvoiceButton('Continue shopping', onPressed: home),
          const SizedBox(height: 10),
          Row(
            children: [
              _TextLink(
                'invoice_download',
                'Download receipt',
                () => _open(InvoiceAction.download),
              ),
              _TextLink(
                'invoice_share',
                'Share confirmation',
                () => _open(InvoiceAction.share),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TextLink extends StatelessWidget {
  const _TextLink(this.icon, this.label, this.onTap);

  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              spacing: 6,
              children: [
                invoiceIcon(icon),
                Text(
                  label,
                  style: InvoiceText.label.copyWith(
                    color: SellerColors.greenText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
