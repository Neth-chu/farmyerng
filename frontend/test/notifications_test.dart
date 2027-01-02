import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/notifications.dart';
import 'package:farmyerng/data/order_api.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/account_screen.dart';
import 'package:farmyerng/screens/alerts_screen.dart';
import 'package:farmyerng/screens/choose_account_screen.dart';
import 'package:farmyerng/screens/home_screen.dart';
import 'package:farmyerng/screens/notification_detail_screen.dart';
import 'package:farmyerng/screens/notifications_screen.dart';
import 'package:farmyerng/screens/order_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'orders_test.dart' show FakeOrderList, orderJson;
import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi;

void main() {
  late FakeOrderList api;

  Future<void> signIn(int id) => AuthSession.instance.signIn(
    token: 'token-$id',
    user: AuthUser(id: id, name: 'Dara Sok'),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CartStore.instance = CartStore();
    NotificationStore.instance = NotificationStore();
    final now = DateTime.now().toUtc().toIso8601String();
    api = FakeOrderList([
      orderJson(status: 'confirmed')..['updated_at'] = now,
      orderJson(
        id: 2,
        number: 'ORD-20261218-002',
        status: 'cancelled',
        method: 'aba_khqr',
        payment: 'failed',
        total: 13,
        date: '2026-12-18',
      ),
      orderJson(
        id: 3,
        number: 'ORD-20261217-001',
        method: 'aba_khqr',
        payment: 'paid',
        date: '2026-12-17',
      ),
    ]);
    OrderApi.instance = OrderApi(client: api.client);
    AuthSession.instance.store = MemoryTokenStore();
    await signIn(7);
  });
  tearDown(resetSession);

  Future<void> open(WidgetTester tester, {Size size = largePhone}) async {
    usePhone(tester, size);
    await tester.pumpWidget(const MaterialApp(home: NotificationsScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> swipe(WidgetTester tester, String title) async {
    await tester.ensureVisible(find.text(title));
    await tester.drag(find.text(title), const Offset(-200, 0));
    await tester.pumpAndSettle();
  }

  testWidgets('Home and Profile open it, and back returns there', (
    tester,
  ) async {
    usePhone(tester);
    await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(HomeScreen),
        matching: labelled('Notifications'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    await tester.tap(labelled('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await tapText(tester, 'Profile');
    await tapText(tester, 'Notifications');
    expect(find.byType(NotificationsScreen), findsOneWidget);
    await tester.tap(labelled('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);
  });

  testWidgets('shows what happened to the orders, today first', (tester) async {
    await open(tester);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Earlier'), findsOneWidget);
    expect(find.text('Order confirmed'), findsOneWidget);
    expect(find.text("Payment didn't go through"), findsOneWidget);
    expect(find.text('Sweet mango + 2 more, \$13.00'), findsOneWidget);
    expect(find.text('Payment successful'), findsOneWidget);
    // Two placed orders; the one with the failed payment never was.
    expect(find.text('Order placed'), findsNWidgets(2));
    expect(find.text('Order cancelled'), findsNothing);
    expect(find.text('5 unread'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Order confirmed')).dy,
      lessThan(tester.getTopLeft(find.text('Earlier')).dy),
    );
  });

  testWidgets('tabs filter, and empty ones say so', (tester) async {
    await open(tester);
    await tapText(tester, 'Payments');
    expect(find.text('2 unread'), findsOneWidget);
    expect(find.text('Order confirmed'), findsNothing);
    for (final (tab, title) in [
      ('Messages', 'No messages yet'),
      ('Promotions', 'No promotions yet'),
      ('System', 'No system news yet'),
    ]) {
      await tapText(tester, tab);
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('alerts: important first, and dismissing reads them', (
    tester,
  ) async {
    api.orders = [
      ...api.orders,
      orderJson(id: 4, number: 'ORD-20261216-001', status: 'out_for_delivery'),
      orderJson(
        id: 5,
        number: 'ORD-20261215-001',
        method: 'aba_khqr',
        payment: 'review',
      ),
    ];
    await open(tester, size: const Size(430, 2000));
    await tapText(tester, '3 important alerts');
    expect(find.byType(AlertsScreen), findsOneWidget);
    double y(String text) => tester.getTopLeft(find.text(text).first).dy;
    expect(find.text('High priority'), findsNWidgets(2));
    expect(y('High priority'), lessThan(y('Medium')));
    expect(y('Medium'), lessThan(y('Low')));
    expect(
      find.text(
        'Your payment of \$13.00 for order ORD-20261218-002 '
        'could not be completed.',
      ),
      findsOneWidget,
    );

    while (find.text('Dismiss').evaluate().isNotEmpty) {
      await tester.tap(find.text('Dismiss').first);
      await tester.pumpAndSettle();
    }
    expect(find.text('No alerts'), findsOneWidget);
    await tester.tap(labelled('Back to notifications'));
    await tester.pumpAndSettle();
    // Still in the list, just read.
    expect(find.textContaining('important alert'), findsNothing);
    expect(find.text("Payment didn't go through"), findsOneWidget);
  });

  testWidgets('an alert opens its order', (tester) async {
    await open(tester);
    await tapText(tester, '1 important alert');
    await tester.tap(find.text('View order').first);
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailsScreen), findsOneWidget);
    expect(find.text('ORD-20261218-002'), findsOneWidget);
  });

  testWidgets('opening one reads it, and leads to the order', (tester) async {
    await open(tester);
    await tapText(tester, 'Order confirmed');
    expect(find.byType(NotificationDetailScreen), findsOneWidget);
    expect(
      find.text('Your order ORD-20261219-001 has been successfully confirmed.'),
      findsOneWidget,
    );
    await tapText(tester, 'View order details');
    expect(find.byType(OrderDetailsScreen), findsOneWidget);
    await tester.tap(labelled('Back to my orders'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Back to notifications');
    expect(find.text('4 unread'), findsOneWidget);
  });

  testWidgets('deleting from its page goes back, with undo', (tester) async {
    await open(tester);
    await tapText(tester, 'Order confirmed');
    await tester.tap(labelled('Delete notification'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationDetailScreen), findsNothing);
    expect(find.text('Order confirmed'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Order confirmed'), findsOneWidget);
  });

  testWidgets('mark all as read is remembered, for this account only', (
    tester,
  ) async {
    await open(tester);
    await tapText(tester, 'Mark all as read');
    expect(find.text('All read'), findsOneWidget);
    expect(find.text('Mark all as read'), findsNothing);
    expect(find.text('1 important alert'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    NotificationStore.instance = NotificationStore();
    await open(tester);
    expect(find.text('All read'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await signIn(8);
    await open(tester);
    expect(find.text('5 unread'), findsOneWidget);
  });

  testWidgets('swipe to read, or delete and undo', (tester) async {
    await open(tester);
    await swipe(tester, 'Order confirmed');
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(find.text('4 unread'), findsOneWidget);

    await swipe(tester, 'Order confirmed');
    expect(find.text('Read'), findsNothing);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Order confirmed'), findsNothing);
    expect(find.text('Today'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Order confirmed'), findsOneWidget);
  });

  testWidgets('search finds by title, number or product', (tester) async {
    await open(tester);
    await tester.tap(labelled('Search notifications'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'CONFIRMED');
    await tester.pumpAndSettle();
    expect(find.text('2 results'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '20261218-002');
    await tester.pumpAndSettle();
    expect(find.text('1 result'), findsOneWidget);
    expect(find.text("Payment didn't go through"), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('0 results'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Search by order number'), findsOneWidget);
  });

  testWidgets('guests can sign in', (tester) async {
    await AuthSession.instance.signOut();
    await open(tester);
    expect(find.text('Sign in to see your notifications'), findsOneWidget);
    expect(api.listCalls, 0);
    await tapText(tester, 'Sign in');
    expect(find.byType(ChooseAccountTypeScreen), findsOneWidget);
  });

  testWidgets('a failed load can be tried again', (tester) async {
    api.fail = true;
    await open(tester);
    expect(find.text('Could not load your notifications'), findsOneWidget);
    api.fail = false;
    await tapText(tester, 'Try again');
    expect(find.text('5 unread'), findsOneWidget);
  });

  testWidgets('no orders means no notifications', (tester) async {
    api.orders = [];
    await open(tester);
    expect(find.text('No notifications yet'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: smallPhone);
    await swipe(tester, 'Order confirmed');
    expect(tester.takeException(), isNull);
    Future<void> reveal(String text, double step) => tester.scrollUntilVisible(
      find.text(text),
      step,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await reveal('1 important alert', -100);
    await tapText(tester, '1 important alert');
    expect(find.byType(AlertsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(labelled('Back to notifications'));
    await tester.pumpAndSettle();
    await reveal("Payment didn't go through", 100);
    await tapText(tester, "Payment didn't go through");
    expect(find.byType(NotificationDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
