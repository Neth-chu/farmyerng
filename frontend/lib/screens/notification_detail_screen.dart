import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/notifications.dart';
import '../theme/brand.dart';
import '../widgets/notification_card.dart';
import '../widgets/notification_page.dart';
import '../widgets/summary_card.dart';
import 'order_details_screen.dart';

/// Figma "Customer · Notification details": one notification in full.
class NotificationDetailScreen extends StatelessWidget {
  const NotificationDetailScreen({super.key, required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final (icon, tile) = notificationIcon(n.look);
    return NotificationPage(
      title: 'Notification',
      backLabel: 'Back',
      actions: [
        HeaderButton(
          icon: 'notif_delete',
          label: 'Delete notification',
          onTap: () {
            deleteNotification(context, n);
            Navigator.of(context).pop();
          },
        ),
      ],
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Brand.card,
            border: Border.all(color: SellerColors.border),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tile,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: SvgPicture.asset(
                  n.look == NotificationLook.order
                      ? 'assets/icons/notif_detail_order.svg'
                      : 'assets/icons/$icon.svg',
                  width: 32,
                  height: 32,
                ),
              ),
              Text(
                n.title,
                style: const TextStyle(
                  fontSize: 22,
                  height: 28 / 22,
                  fontWeight: FontWeight.w700,
                  color: SellerColors.text,
                ),
              ),
              Text(
                n.detail,
                style: const TextStyle(
                  fontSize: 15,
                  height: 22 / 15,
                  color: SellerColors.text,
                ),
              ),
              const Divider(
                height: 1,
                thickness: 1,
                color: SellerColors.border,
              ),
              _Fact('Date', notificationDate(n.at)),
              _Fact('Order', n.order.number),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GreenButton(
          label: 'View order details',
          height: 54,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => OrderDetailsScreen(order: n.order),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 54,
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              backgroundColor: Brand.card,
              foregroundColor: SellerColors.greenText,
              side: const BorderSide(color: SellerColors.border),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontFamily: Fonts.inter,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Back to notifications'),
          ),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            height: 22 / 15,
            color: SellerColors.muted,
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 14,
              height: 20 / 14,
              fontWeight: FontWeight.w600,
              color: SellerColors.text,
            ),
          ),
        ),
      ],
    );
  }
}
