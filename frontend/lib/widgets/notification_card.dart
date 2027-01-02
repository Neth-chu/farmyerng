import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/notifications.dart';
import '../screens/notification_detail_screen.dart';
import '../screens/orders_screen.dart' show shortDate;
import '../theme/brand.dart';

bool _isToday(DateTime at) => DateUtils.isSameDay(at, DateTime.now());

/// "11:50" today, "18 Dec, 09:00" before.
String notificationTime(DateTime at) =>
    _isToday(at) ? _clock(at) : notificationDate(at);

/// "18 Dec, 09:00"
String notificationDate(DateTime at) => '${shortDate(at)}, ${_clock(at)}';

String _clock(DateTime at) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(at.hour)}:${two(at.minute)}';
}

/// Deletes [n] and offers to bring it back.
void deleteNotification(BuildContext context, AppNotification n) {
  final store = NotificationStore.instance;
  // Deleting can remove the widget behind [context], so look this up first.
  final messenger = ScaffoldMessenger.of(context);
  store.delete(n);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text('Notification deleted.'),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => store.restore(n),
        ),
      ),
    );
}

/// The icon and tile colour of a notification.
(String, Color) notificationIcon(NotificationLook look) => switch (look) {
  NotificationLook.order => ('seller_orders_q', SellerColors.softGreen),
  NotificationLook.payment => ('seller_dollar_q', SellerColors.softGreen),
  NotificationLook.warning => ('notif_alert', SellerColors.softOrange),
  NotificationLook.problem => ('notif_payment_failed', SellerColors.softError),
  NotificationLook.refund => ('notif_refund', SellerColors.neutral),
};

/// "Today" and "Earlier", each with its card (Figma "Customer ·
/// Notifications").
List<Widget> notificationSections(List<AppNotification> items) {
  final today = items.where((n) => _isToday(n.at)).toList();
  final earlier = items.where((n) => !_isToday(n.at)).toList();
  return [
    for (final (title, group) in [('Today', today), ('Earlier', earlier)])
      if (group.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            height: 22 / 16,
            fontWeight: FontWeight.w600,
            color: SellerColors.text,
          ),
        ),
        const SizedBox(height: 14),
        NotificationCard(items: group),
      ],
  ];
}

/// A white card of notifications. Tapping one opens it; swiping it
/// left shows Read and Delete.
class NotificationCard extends StatefulWidget {
  const NotificationCard({super.key, required this.items});

  final List<AppNotification> items;

  @override
  State<NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends State<NotificationCard> {
  /// The one swiped open, if any.
  String? _open;

  void _view(AppNotification n) {
    if (_open != null) return setState(() => _open = null);
    NotificationStore.instance.markRead([n]);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationDetailScreen(notification: n),
      ),
    );
  }

  void _read(AppNotification n) {
    setState(() => _open = null);
    NotificationStore.instance.markRead([n]);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Brand.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: SellerColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: Column(
          children: [
            for (final (i, n) in widget.items.indexed) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 16,
                  endIndent: 16,
                  color: SellerColors.border,
                ),
              _SwipeRow(
                key: ValueKey(n.id),
                unread: NotificationStore.instance.isUnread(n),
                open: _open == n.id,
                onOpen: (open) => setState(
                  () => _open = open
                      ? n.id
                      : _open == n.id
                      ? null
                      : _open,
                ),
                onRead: () => _read(n),
                onDelete: () => deleteNotification(context, n),
                child: _Row(
                  notification: n,
                  onTap: () => _view(n),
                  // The card's 2px inset, kept inside so swiping fills it.
                  padding: EdgeInsets.fromLTRB(
                    16,
                    i == 0 ? 14 : 12,
                    16,
                    i == widget.items.length - 1 ? 14 : 12,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Figma "Swipe actions": [child] slides left over the buttons.
class _SwipeRow extends StatefulWidget {
  const _SwipeRow({
    super.key,
    required this.unread,
    required this.open,
    required this.onOpen,
    required this.onRead,
    required this.onDelete,
    required this.child,
  });

  final bool unread;
  final bool open;
  final ValueChanged<bool> onOpen;
  final VoidCallback onRead;
  final VoidCallback onDelete;
  final Widget child;

  @override
  State<_SwipeRow> createState() => _SwipeRowState();
}

class _SwipeRowState extends State<_SwipeRow>
    with SingleTickerProviderStateMixin {
  static const _button = 68.0;

  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );

  double get _width => widget.unread ? _button * 2 : _button;

  @override
  void didUpdateWidget(_SwipeRow old) {
    super.didUpdateWidget(old);
    if (widget.open != old.open) _settle(widget.open);
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  void _settle(bool open) =>
      _slide.animateTo(open ? 1 : 0, curve: Curves.easeOut);

  void _dragEnd(DragEndDetails d) {
    final speed = d.primaryVelocity ?? 0;
    final open = speed.abs() > 300 ? speed < 0 : _slide.value > 0.5;
    _settle(open);
    if (open != widget.open) widget.onOpen(open);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      customSemanticsActions: {
        if (widget.unread)
          const CustomSemanticsAction(label: 'Mark as read'): widget.onRead,
        const CustomSemanticsAction(label: 'Delete'): widget.onDelete,
      },
      child: GestureDetector(
        onHorizontalDragUpdate: (d) =>
            _slide.value -= (d.primaryDelta ?? 0) / _width,
        onHorizontalDragEnd: _dragEnd,
        onHorizontalDragCancel: () => _settle(widget.open),
        child: AnimatedBuilder(
          animation: _slide,
          child: Material(color: Brand.card, child: widget.child),
          builder: (context, child) => ClipRect(
            child: Stack(
              children: [
                if (_slide.value > 0)
                  Positioned.fill(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.unread)
                          _SwipeButton(
                            icon: 'notif_swipe_read',
                            label: 'Read',
                            fill: SellerColors.softGreen,
                            color: SellerColors.greenText,
                            onTap: widget.onRead,
                          ),
                        _SwipeButton(
                          icon: 'edit_trash',
                          label: 'Delete',
                          fill: SellerColors.softError,
                          color: SellerColors.error,
                          onTap: widget.onDelete,
                        ),
                      ],
                    ),
                  ),
                Transform.translate(
                  offset: Offset(-_slide.value * _width, 0),
                  child: child,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwipeButton extends StatelessWidget {
  const _SwipeButton({
    required this.icon,
    required this.label,
    required this.fill,
    required this.color,
    required this.onTap,
  });

  final String icon;
  final String label;
  final Color fill;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fill,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: _SwipeRowState._button,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset('assets/icons/$icon.svg', width: 20, height: 20),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    height: 16 / 12,
                    fontWeight: FontWeight.w600,
                    color: color,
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

class _Row extends StatelessWidget {
  const _Row({
    required this.notification,
    required this.onTap,
    required this.padding,
  });

  final AppNotification notification;
  final VoidCallback onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final unread = NotificationStore.instance.isUnread(n);
    final (icon, tile) = notificationIcon(n.look);
    return Semantics(
      button: true,
      label:
          '${unread ? 'Unread. ' : ''}${n.title}. ${n.text} '
          '${n.order.number}, ${notificationTime(n.at)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tile,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SvgPicture.asset(
                  'assets/icons/$icon.svg',
                  width: 20,
                  height: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      n.title,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 20 / 14,
                        fontWeight: FontWeight.w600,
                        color: SellerColors.text,
                      ),
                    ),
                    Text(n.text, style: _caption(SellerColors.muted)),
                    Text(n.order.number, style: _caption(SellerColors.text)),
                    // The action drops to its own line when large text needs it.
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            notificationTime(n.at),
                            style: const TextStyle(
                              fontSize: 12,
                              height: 16 / 12,
                              fontWeight: FontWeight.w600,
                              color: SellerColors.muted,
                            ),
                          ),
                          Text(
                            'View order',
                            style: _caption(SellerColors.greenText),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (unread) ...[
                const SizedBox(width: 12),
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: SellerColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static TextStyle _caption(Color color) =>
      TextStyle(fontSize: 13, height: 18 / 13, color: color);
}
