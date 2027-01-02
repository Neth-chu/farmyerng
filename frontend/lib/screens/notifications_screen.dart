import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/auth_session.dart';
import '../data/notifications.dart';
import '../theme/brand.dart';
import '../widgets/auth/auth_controls.dart';
import '../widgets/message_card.dart';
import '../widgets/notification_card.dart';
import '../widgets/notification_page.dart';
import '../widgets/skeleton.dart';
import 'alerts_screen.dart';
import 'choose_account_screen.dart';

const _body = TextStyle(
  fontSize: 15,
  height: 22 / 15,
  color: SellerColors.muted,
);

const _label = TextStyle(
  fontSize: 14,
  height: 20 / 14,
  fontWeight: FontWeight.w600,
);

/// Figma "Customer · Notifications": news about the customer's orders and
/// payments, by tab.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()));

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _store = NotificationStore.instance;
  NotificationTab _tab = NotificationTab.all;

  @override
  void initState() {
    super.initState();
    // After this frame: loading tells listeners right away.
    WidgetsBinding.instance.addPostFrameCallback((_) => _store.load());
  }

  List<Widget> _content() {
    if (!AuthSession.instance.isSignedIn) {
      return [
        const SizedBox(height: 14),
        MessageCard(
          emoji: '🔔',
          title: 'Sign in to see your notifications',
          text: 'News about your orders and payments shows here.',
          action: 'Sign in',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ChooseAccountTypeScreen(),
            ),
          ),
        ),
      ];
    }
    if (_store.items == null) {
      return [
        const SizedBox(height: 14),
        if (_store.error case final error?)
          MessageCard(
            emoji: '📡',
            title: 'Could not load your notifications',
            text: error,
            action: 'Try again',
            onAction: _store.load,
          )
        else
          const _LoadingCard(),
      ];
    }

    final shown = _store.inTab(_tab);
    if (shown.isEmpty) {
      final (title, text) = switch (_tab) {
        NotificationTab.all => (
          'No notifications yet',
          'News about your orders and payments shows here.',
        ),
        NotificationTab.orders => (
          'No order news yet',
          'You will see each step of your orders here.',
        ),
        NotificationTab.payments => (
          'No payment news yet',
          'Online payments and refunds show here.',
        ),
        NotificationTab.messages => (
          'No messages yet',
          'Messages from farmers will show here.',
        ),
        NotificationTab.promotions => (
          'No promotions yet',
          'Special offers will show here.',
        ),
        NotificationTab.system => (
          'No system news yet',
          'News about your account will show here.',
        ),
      };
      return [
        const SizedBox(height: 14),
        MessageCard(emoji: '🔔', title: title, text: text),
      ];
    }

    final unread = _store.unreadIn(_tab);
    final alerts = _tab == NotificationTab.all
        ? _store.alerts.where((n) => n.isImportant).length
        : 0;
    return [
      const SizedBox(height: 14),
      _UnreadRow(unread: unread, onMarkAll: () => _store.markRead(shown)),
      if (alerts > 0) ...[
        const SizedBox(height: 14),
        _AlertsLink(count: alerts, onTap: () => AlertsScreen.open(context)),
      ],
      ...notificationSections(shown),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_store, AuthSession.instance]),
      builder: (context, _) => NotificationPage(
        title: 'Notifications',
        backLabel: 'Back',
        onRefresh: _store.load,
        actions: [
          if (AuthSession.instance.isSignedIn)
            HeaderButton(
              icon: 'notif_search',
              label: 'Search notifications',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const _NotificationSearchScreen(),
                ),
              ),
            ),
          Builder(
            builder: (context) => HeaderButton(
              icon: 'notif_settings',
              label: 'Notification settings',
              onTap: () => showComingSoon(context, 'Notification settings'),
            ),
          ),
        ],
        children: [
          if (AuthSession.instance.isSignedIn)
            _Tabs(
              selected: _tab,
              onSelect: (tab) => setState(() => _tab = tab),
            ),
          ..._content(),
        ],
      ),
    );
  }
}

/// Figma "Customer · Notifications · Search".
class _NotificationSearchScreen extends StatefulWidget {
  const _NotificationSearchScreen();

  @override
  State<_NotificationSearchScreen> createState() =>
      _NotificationSearchScreenState();
}

class _NotificationSearchScreenState extends State<_NotificationSearchScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = NotificationStore.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([store, _query]),
      builder: (context, _) {
        final found = _query.text.trim().isEmpty
            ? null
            : store
                  .inTab(NotificationTab.all)
                  .where((n) => n.matches(_query.text))
                  .toList();
        return NotificationPage(
          title: 'Search notifications',
          backLabel: 'Back to notifications',
          children: [
            _SearchBox(controller: _query),
            const SizedBox(height: 14),
            Text(switch (found?.length) {
              null => 'Search by order number, product or news.',
              1 => '1 result',
              final n => '$n results',
            }, style: _body),
            if (found != null && found.isNotEmpty) ...[
              const SizedBox(height: 14),
              NotificationCard(items: found),
            ],
          ],
        );
      },
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelect});

  final NotificationTab selected;
  final ValueChanged<NotificationTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 8,
        children: [
          for (final tab in NotificationTab.values)
            _TabPill(
              tab: tab,
              selected: tab == selected,
              unread: NotificationStore.instance.unreadIn(tab),
              onTap: () => onSelect(tab),
            ),
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.tab,
    required this.selected,
    required this.unread,
    required this.onTap,
  });

  final NotificationTab tab;
  final bool selected;
  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: unread > 0 ? '${tab.label}, $unread unread' : tab.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? SellerColors.primary : Brand.card,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? SellerColors.primary : SellerColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            onTap();
            // Bring a half-hidden tab fully into view.
            Scrollable.ensureVisible(
              context,
              alignment: 0.5,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Row(
              spacing: 6,
              children: [
                Text(
                  tab.label,
                  style: _label.copyWith(
                    color: selected ? Brand.card : SellerColors.text,
                  ),
                ),
                if (unread > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? Brand.card : SellerColors.softGreen,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '$unread',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 16 / 12,
                        fontWeight: FontWeight.w600,
                        color: SellerColors.greenText,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnreadRow extends StatelessWidget {
  const _UnreadRow({required this.unread, required this.onMarkAll});

  final int unread;
  final VoidCallback onMarkAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      width: double.infinity,
      alignment: Alignment.centerLeft,
      // The button drops to its own line when large text needs it.
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(unread == 0 ? 'All read' : '$unread unread', style: _body),
            if (unread > 0)
              InkWell(
                onTap: onMarkAll,
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      SvgPicture.asset('assets/icons/notif_mark_read.svg'),
                      Flexible(
                        child: Text(
                          'Mark all as read',
                          style: _label.copyWith(color: SellerColors.greenText),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// How many alerts need a look; opens the Alerts page.
class _AlertsLink extends StatelessWidget {
  const _AlertsLink({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SellerColors.softOrange,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            spacing: 12,
            children: [
              SvgPicture.asset('assets/icons/notif_alert.svg'),
              Expanded(
                child: Text(
                  count == 1 ? '1 important alert' : '$count important alerts',
                  style: _label.copyWith(color: SellerColors.text),
                ),
              ),
              SvgPicture.asset('assets/icons/notif_alert_chevron.svg'),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.only(left: 15),
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.primary),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          SvgPicture.asset(
            'assets/icons/products_search.svg',
            width: 20,
            height: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              style: _body.copyWith(color: SellerColors.text),
              decoration: const InputDecoration.collapsed(
                hintText: 'Search notifications',
                hintStyle: TextStyle(color: SellerColors.muted),
              ),
            ),
          ),
          if (controller.text.isEmpty)
            const SizedBox(width: 15)
          else
            IconButton(
              tooltip: 'Clear search',
              constraints: const BoxConstraints.tightFor(width: 46, height: 46),
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: controller.clear,
              icon: SvgPicture.asset('assets/icons/notif_clear.svg'),
            ),
        ],
      ),
    );
  }
}

/// Three rows while the notifications load.
class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      label: 'Loading your notifications',
      child: SkeletonCard(
        radius: 17,
        child: Column(
          spacing: 24,
          children: [
            for (var i = 0; i < 3; i++)
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bone(width: 40, height: 40, radius: 12),
                  SizedBox(width: 12),
                  Expanded(child: SkeletonLines([0.5, 0.9, 0.3])),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
