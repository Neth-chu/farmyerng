import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/notifications.dart';
import '../theme/brand.dart';
import '../widgets/message_card.dart';
import '../widgets/notification_card.dart';
import '../widgets/notification_page.dart';
import 'order_details_screen.dart';

const _label = TextStyle(
  fontSize: 14,
  height: 20 / 14,
  fontWeight: FontWeight.w600,
);

const _micro = TextStyle(
  fontSize: 12,
  height: 16 / 12,
  fontWeight: FontWeight.w600,
);

/// Figma "Customer · Alert center": unread alerts, most important first.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const AlertsScreen()));

  @override
  Widget build(BuildContext context) {
    final store = NotificationStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final alerts = store.alerts;
        return NotificationPage(
          title: 'Alerts',
          backLabel: 'Back to notifications',
          onRefresh: store.load,
          children: [
            if (alerts.isEmpty)
              const MessageCard(
                emoji: '✅',
                title: 'No alerts',
                text: 'You have seen everything important.',
              ),
            for (final (i, n) in alerts.indexed) ...[
              if (i > 0) const SizedBox(height: 14),
              _AlertCard(key: ValueKey(n.id), alert: n, kind: n.alert!),
            ],
          ],
        );
      },
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({super.key, required this.alert, required this.kind});

  final AppNotification alert;
  final AlertKind kind;

  @override
  Widget build(BuildContext context) {
    final (icon, tile) = switch (kind) {
      AlertKind.order => ('notif_truck', SellerColors.softGreen),
      AlertKind.error => ('notif_error', SellerColors.softError),
      AlertKind.warning => ('notif_alert', SellerColors.softOrange),
      AlertKind.payment => ('seller_dollar_q', SellerColors.softGreen),
      AlertKind.success => ('notif_success', SellerColors.softGreen),
    };
    final (fill, color) = switch (kind.priority) {
      AlertPriority.high => (SellerColors.softError, SellerColors.error),
      AlertPriority.medium => (
        SellerColors.softOrange,
        SellerColors.orangeText,
      ),
      AlertPriority.low => (SellerColors.neutral, SellerColors.text),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tile,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SvgPicture.asset('assets/icons/$icon.svg'),
              ),
              const SizedBox(width: 12),
              // The priority drops to its own line when large text needs it.
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          kind.label,
                          style: _label.copyWith(color: SellerColors.text),
                        ),
                        Text(
                          notificationTime(alert.at),
                          style: _micro.copyWith(color: SellerColors.muted),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        kind.priority.label,
                        style: _micro.copyWith(color: color),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Text(
            alert.detail,
            style: const TextStyle(
              fontSize: 15,
              height: 22 / 15,
              color: SellerColors.text,
            ),
          ),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: _Action(
                  label: 'View order',
                  fill: SellerColors.softGreen,
                  color: SellerColors.greenText,
                  onTap: () {
                    NotificationStore.instance.markRead([alert]);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => OrderDetailsScreen(order: alert.order),
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: _Action(
                  label: 'Dismiss',
                  border: SellerColors.border,
                  color: SellerColors.muted,
                  onTap: () => NotificationStore.instance.markRead([alert]),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Half-width 44px pill.
class _Action extends StatelessWidget {
  const _Action({
    required this.label,
    required this.color,
    required this.onTap,
    this.fill = Brand.card,
    this.border,
  });

  final String label;
  final Color color;
  final Color fill;
  final Color? border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: fill,
        shape: StadiumBorder(
          side: border == null ? BorderSide.none : BorderSide(color: border!),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: _label.copyWith(color: color),
            ),
          ),
        ),
      ),
    );
  }
}
