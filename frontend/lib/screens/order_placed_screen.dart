import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/order_api.dart';
import '../theme/brand.dart';
import '../widgets/summary_card.dart';

/// Figma "Order placed": the order number, when and where it arrives, and
/// what to pay. "Back to home" returns to the shop.
class OrderPlacedScreen extends StatelessWidget {
  const OrderPlacedScreen({super.key, required this.order, required this.slot});

  final PlacedOrder order;
  final DeliverySlot slot;

  @override
  Widget build(BuildContext context) {
    final cash = order.paymentMethod == PaymentMethod.cash;
    final tall = MediaQuery.sizeOf(context).height >= 800;
    return Scaffold(
      backgroundColor: Brand.cream,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: EdgeInsets.fromLTRB(20, tall ? 110 : 40, 20, 32),
              children: [
                Center(
                  child: Container(
                    width: 86,
                    height: 86,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: CheckoutColors.successTile,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: SvgPicture.asset(
                      'assets/icons/check.svg',
                      width: 48,
                      height: 48,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Semantics(
                  header: true,
                  liveRegion: true,
                  child: const Text(
                    'Order placed!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 35,
                      fontWeight: FontWeight.w700,
                      color: SellerColors.text,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: SizedBox(
                    width: 300,
                    child: Text(
                      cash
                          ? 'Pay ${dollars(order.total)} in cash when your '
                                "order arrives. We'll create your invoice "
                                'after you pay.'
                          : 'Thank you! We sent your order to the farms.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 22 / 15,
                        color: SellerColors.muted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                SummaryCard(
                  gap: 13,
                  rows: [
                    ('Order number', order.number),
                    ('Delivery', slot.summary),
                    ('Address', order.addressLine),
                    ('Payment', order.paymentMethod.label),
                  ],
                  totalLabel: cash ? 'To pay on delivery' : 'Total paid',
                  total: order.total,
                ),
                const SizedBox(height: 28),
                GreenButton(
                  label: 'Back to home',
                  onPressed: () =>
                      Navigator.of(context).popUntil((r) => r.isFirst),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
