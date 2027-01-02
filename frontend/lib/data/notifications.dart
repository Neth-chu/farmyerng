import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/summary_card.dart' show dollars;
import 'auth_session.dart';
import 'farmer_api.dart' show FormApiException;
import 'order_api.dart';

/// The tabs on the Notifications page.
enum NotificationTab {
  all('All'),
  orders('Orders'),
  payments('Payments'),
  messages('Messages'),
  promotions('Promotions'),
  system('System');

  const NotificationTab(this.label);

  final String label;
}

/// How a notification looks: its icon and tile colour.
enum NotificationLook { order, payment, warning, problem, refund }

/// How much an alert matters; the most important come first.
enum AlertPriority {
  high('High priority'),
  medium('Medium'),
  low('Low');

  const AlertPriority(this.label);

  final String label;
}

/// The kinds of cards on the Alerts page.
enum AlertKind {
  order('Order', AlertPriority.high),
  error('Error', AlertPriority.high),
  warning('Warning', AlertPriority.medium),
  payment('Payment', AlertPriority.low),
  success('Success', AlertPriority.low);

  const AlertKind(this.label, this.priority);

  final String label;
  final AlertPriority priority;
}

/// Something that happened to one of the customer's orders.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.tab,
    required this.look,
    required this.title,
    required this.text,
    required this.detail,
    required this.at,
    required this.order,
    this.alert,
  });

  /// Stays the same between loads, so "read" can be remembered.
  final String id;
  final NotificationTab tab;
  final NotificationLook look;
  final String title;
  final String text;

  /// The whole story, naming the order: its own page and its alert.
  final String detail;
  final DateTime at;
  final CustomerOrder order;

  /// Its card on the Alerts page; null when it isn't worth one.
  final AlertKind? alert;

  /// Counted in "important alerts".
  bool get isImportant => alert != null && alert!.priority != AlertPriority.low;

  bool matches(String query) {
    final text = '$title ${this.text} ${order.number} ${order.title}';
    return text.toLowerCase().contains(query.trim().toLowerCase());
  }

  /// What the orders say has happened, newest first.
  static List<AppNotification> fromOrders(List<CustomerOrder> orders) =>
      [for (final order in orders) ..._fromOrder(order)]
        ..sort((a, b) => b.at.compareTo(a.at));

  static Iterable<AppNotification> _fromOrder(CustomerOrder o) sync* {
    final placed = o.placedAt;
    if (placed == null) return;
    final changed = o.updatedAt ?? placed;
    final paid = o.paymentCheckedAt ?? placed;

    AppNotification order(
      OrderStatus status,
      String title,
      String text,
      String detail,
      DateTime at, [
      AlertKind? alert,
    ]) => AppNotification(
      id: 'order:${o.id}:${status.code}',
      tab: NotificationTab.orders,
      look: NotificationLook.order,
      title: title,
      text: text,
      detail: detail,
      at: at,
      order: o,
      alert: alert,
    );
    AppNotification payment(
      NotificationLook look,
      String title,
      String text,
      String detail,
      DateTime at, [
      AlertKind? alert,
    ]) => AppNotification(
      id: 'payment:${o.id}:${o.paymentStatus}',
      tab: NotificationTab.payments,
      look: look,
      title: title,
      text: text,
      detail: detail,
      at: at,
      order: o,
      alert: alert,
    );

    final amount = '${o.title}, ${dollars(o.total)}';
    final sum = '${dollars(o.total)} for order ${o.number}';
    switch (o.paymentStatus) {
      // An order is only placed once its online payment goes through.
      case 'failed' || 'expired':
        yield payment(
          NotificationLook.problem,
          "Payment didn't go through",
          amount,
          'Your payment of $sum could not be completed.',
          paid,
          AlertKind.error,
        );
        return;
      case 'review':
        yield payment(
          NotificationLook.warning,
          'Payment being checked',
          amount,
          'Your payment of $sum is being checked.',
          paid,
          AlertKind.warning,
        );
        return;
      case 'paid':
        yield payment(
          NotificationLook.payment,
          'Payment successful',
          'Your payment has been confirmed.',
          'Your payment of $sum has been confirmed.',
          paid,
          AlertKind.payment,
        );
      case 'refunded':
        yield payment(
          NotificationLook.refund,
          'Refund sent',
          amount,
          'Your refund of $sum has been sent.',
          changed,
        );
    }

    yield order(
      OrderStatus.placed,
      'Order placed',
      'Your order was placed successfully.',
      'Your order ${o.number} was placed successfully.',
      paid,
      // Old news once the order has moved on.
      o.status == OrderStatus.placed ? AlertKind.success : null,
    );
    final news = switch (o.status) {
      OrderStatus.placed => null,
      OrderStatus.confirmed => (
        'Order confirmed',
        'Your order has been successfully confirmed.',
        'Your order ${o.number} has been successfully confirmed.',
        null,
      ),
      OrderStatus.preparing => (
        'Order being prepared',
        'The farm is preparing your order.',
        'The farm is preparing your order ${o.number}.',
        null,
      ),
      OrderStatus.outForDelivery => (
        'Order on the way',
        'Your order is out for delivery.',
        'Your order ${o.number} is out for delivery.',
        AlertKind.order,
      ),
      OrderStatus.delivered => (
        'Order delivered',
        'Your order has been delivered.',
        'Your order ${o.number} has been delivered.',
        null,
      ),
      OrderStatus.cancelled => (
        'Order cancelled',
        'Your order has been cancelled.',
        'Your order ${o.number} has been cancelled.',
        AlertKind.warning,
      ),
    };
    if (news != null) {
      yield order(o.status, news.$1, news.$2, news.$3, changed, news.$4);
    }
  }
}

/// The signed-in customer's notifications. Which ones were read or deleted is
/// kept on this phone, separately for each account.
class NotificationStore extends ChangeNotifier {
  NotificationStore();

  static NotificationStore instance = NotificationStore();

  List<AppNotification>? _all;
  Set<String> _read = {};
  Set<String> _deleted = {};
  int? _account;
  String? _error;
  bool _loading = false;

  /// Null until the first load finishes.
  List<AppNotification>? get items {
    if (_account != AuthSession.instance.user?.id) return null;
    return _all?.where((n) => !_deleted.contains(n.id)).toList();
  }

  String? get error => _error;

  bool isUnread(AppNotification n) => !_read.contains(n.id);

  List<AppNotification> inTab(NotificationTab tab) => [
    for (final n in items ?? const <AppNotification>[])
      if (tab == NotificationTab.all || n.tab == tab) n,
  ];

  int unreadIn(NotificationTab tab) => inTab(tab).where(isUnread).length;

  /// Unread alerts, the most important first. Dismissing one reads it.
  List<AppNotification> get alerts =>
      [
        for (final n in items ?? const <AppNotification>[])
          if (n.alert != null && isUnread(n)) n,
      ]..sort((a, b) {
        final first = a.alert!.priority.index - b.alert!.priority.index;
        return first != 0 ? first : b.at.compareTo(a.at);
      });

  Future<void> load() async {
    final token = AuthSession.instance.token;
    final account = AuthSession.instance.user?.id;
    if (token == null || account == null || _loading) return;
    _loading = true;
    _error = null;
    if (_account != account) _all = null;
    notifyListeners();
    try {
      final orders = await OrderApi.instance.orders(token);
      final (read, deleted) = await _saved(account);
      // Signed out or switched accounts meanwhile.
      if (AuthSession.instance.token != token) return;
      final all = AppNotification.fromOrders(orders);
      final ids = {for (final n in all) n.id};
      // Keep taps made while this was loading; forget ones long gone.
      final same = _account == account;
      _read = {...read, if (same) ..._read}.intersection(ids);
      _deleted = {...deleted, if (same) ..._deleted}.intersection(ids);
      _account = account;
      _all = all;
    } on FormApiException catch (e) {
      _error = e.message;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void markRead(Iterable<AppNotification> notifications) {
    _read = {..._read, for (final n in notifications) n.id};
    notifyListeners();
    _save();
  }

  void delete(AppNotification n) {
    _deleted = {..._deleted, n.id};
    notifyListeners();
    _save();
  }

  void restore(AppNotification n) {
    _deleted = {..._deleted}..remove(n.id);
    notifyListeners();
    _save();
  }

  static String _key(String what, int? account) =>
      'notifications_${what}_v1_$account';

  static Future<(Set<String>, Set<String>)> _saved(int account) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      Set<String> ids(String what) =>
          (prefs.getStringList(_key(what, account)) ?? const []).toSet();
      return (ids('read'), ids('deleted'));
    } catch (_) {
      // Unreadable: everything shows as new.
      return (<String>{}, <String>{});
    }
  }

  Future<void> _save() async {
    final account = _account;
    final read = _read.toList();
    final deleted = _deleted.toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key('read', account), read);
      await prefs.setStringList(_key('deleted', account), deleted);
    } catch (_) {
      // Still remembered until the app closes.
    }
  }
}
