import 'dart:convert';

import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/order_api.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/order_details_screen.dart';
import 'package:farmyerng/screens/orders_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi;

Map<String, dynamic> orderJson({
  int id = 1,
  String number = 'ORD-20261219-001',
  String status = 'placed',
  String method = 'cash',
  String payment = 'unpaid',
  List<Map<String, dynamic>>? items,
  double total = 8,
  String date = '2026-12-19',
}) => {
  'id': id,
  'number': number,
  'status': status,
  'payment': {'method': method, 'status': payment},
  'address': {
    'label': 'Home',
    'line': 'Street 271, Phnom Penh',
    'phone': '+85512345678',
  },
  'delivery': {'date': date, 'window': '4:00 – 6:00 PM'},
  'items':
      items ??
      [
        {
          'product_id': 1,
          'name': 'Sweet mango',
          'emoji': '🥭',
          'tint': '#FFF1CC',
          'farm': 'Sokha Farm',
          'unit': 'kg',
          'unit_price': 1.5,
          'quantity': 2,
          'line_total': 3,
        },
        {
          'product_id': 2,
          'name': 'Bok choy',
          'emoji': '🥬',
          'tint': '#E4F3DC',
          'farm': 'Green Valley',
          'unit': 'bunch',
          'unit_price': 0.8,
          'quantity': 2,
          'line_total': 1.6,
        },
        {
          'product_id': null,
          'name': 'Jasmine rice',
          'emoji': '🌾',
          'tint': null,
          'farm': 'Dara Farm',
          'unit': 'kg',
          'unit_price': 2.4,
          'quantity': 1,
          'line_total': 2.4,
        },
      ],
  'subtotal': 7,
  'delivery_fee': 1,
  'total': total,
  'placed_at': '${date}T04:44:00+00:00',
};

/// Stands in for GET /api/v1/orders and /orders/{id}.
class FakeOrderList {
  FakeOrderList(this.orders);

  List<Map<String, dynamic>> orders;
  int listCalls = 0;
  bool fail = false;

  late final client = MockClient((request) async {
    final path = request.url.path;
    if (fail) return http.Response('{}', 500);
    if (path == '/api/v1/orders') {
      listCalls++;
      return _json({'data': orders});
    }
    final id = int.tryParse(path.split('/').last);
    final order = orders.where((o) => o['id'] == id).firstOrNull;
    return order == null ? http.Response('{}', 404) : _json({'data': order});
  });

  static http.Response _json(Object body) => http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  late FakeOrderList api;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CartStore.instance = CartStore();
    api = FakeOrderList([
      orderJson(),
      orderJson(
        id: 2,
        number: 'ORD-20261218-002',
        method: 'aba_khqr',
        total: 13,
        date: '2026-12-18',
        items: [
          {
            'name': 'Jasmine rice',
            'emoji': '🌾',
            'unit': 'kg',
            'quantity': 1,
            'line_total': 13,
          },
        ],
      ),
      orderJson(id: 3, number: 'ORD-20261215-001', payment: 'failed'),
      orderJson(id: 4, number: 'ORD-20261210-001', payment: 'refunded'),
      orderJson(id: 5, number: 'ORD-20261202-001', status: 'delivered'),
    ]);
    OrderApi.instance = OrderApi(client: api.client);
    AuthSession.instance.store = MemoryTokenStore();
    await AuthSession.instance.signIn(
      token: 'customer-token',
      user: const AuthUser(id: 7, name: 'Dara Sok'),
      remember: false,
    );
  });

  tearDown(resetSession);

  Future<void> openOrders(WidgetTester tester, [Size size = largePhone]) async {
    usePhone(tester, size);
    await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(api.listCalls, 0, reason: 'orders load when the tab opens');
    await tester.tap(labelled('Orders'));
    await tester.pumpAndSettle();
  }

  Finder card(String number) => find.byWidgetPredicate(
    (w) => w is Semantics && (w.properties.label ?? '').startsWith('$number, '),
  );

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      250,
      scrollable: find
          .descendant(
            of: find.byType(OrdersScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lists orders with their status, items and total', (
    tester,
  ) async {
    await openOrders(tester);

    expect(find.text('My orders'), findsOneWidget);
    expect(find.text('Invoice history'), findsOneWidget);
    expect(find.text('ORD-20261219-001'), findsOneWidget);
    expect(find.text('Order placed'), findsOneWidget);
    expect(find.text('Sweet mango + 2 more'), findsWidgets);
    expect(find.text('19 Dec 2026'), findsWidgets);
    expect(find.text('Track order'), findsWidgets);

    expect(
      tester.getSemantics(card('ORD-20261218-002')).label,
      contains('Payment pending'),
      reason: 'an unpaid bank payment',
    );
    expect(
      tester.getSemantics(card('ORD-20261218-002')).label,
      contains('Jasmine rice, \$13.00'),
    );
    await scrollTo(tester, card('ORD-20261202-001'));
    expect(find.text('Payment failed'), findsOneWidget);
    expect(find.text('Refunded'), findsOneWidget);
    expect(find.text('Delivered'), findsOneWidget);
    expect(find.text('View details'), findsWidgets);
    expect(find.text('View status'), findsWidgets);
  });

  testWidgets('an order opens its details and progress', (tester) async {
    await openOrders(tester);
    await tester.tap(card('ORD-20261219-001'));
    await tester.pumpAndSettle();

    expect(find.byType(OrderDetailsScreen), findsOneWidget);
    expect(find.text('Order details'), findsOneWidget);
    expect(find.text('ORD-20261219-001'), findsOneWidget);
    expect(labelled('Order placed, done'), findsOneWidget);
    expect(labelled('Confirmed by farmers, not yet'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Sweet mango'), findsOneWidget);
    expect(find.text('2 kg, Sokha Farm'), findsOneWidget);
    expect(find.text('2 bunches, Green Valley'), findsOneWidget);
    expect(find.text('1 kg, Dara Farm'), findsOneWidget);
    expect(find.text('\$1.60'), findsOneWidget);
    expect(find.text('\$8.00'), findsOneWidget);
    expect(find.text('View invoice'), findsNothing, reason: 'not paid yet');

    await tapText(tester, 'Message the farmer');
    expect(find.text('Chat with farmers is coming soon.'), findsOneWidget);

    await tester.ensureVisible(labelled('Back to my orders'));
    await tester.pumpAndSettle();
    await tester.tap(labelled('Back to my orders'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailsScreen), findsNothing);
    expect(find.text('My orders'), findsOneWidget);
  });

  testWidgets('progress shows the current step and when it arrives', (
    tester,
  ) async {
    final today = DateTime.now();
    final date =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    api.orders = [orderJson(status: 'preparing', date: date)];
    await openOrders(tester);
    await tester.tap(card('ORD-20261219-001'));
    await tester.pumpAndSettle();

    expect(labelled('Confirmed by farmers, done'), findsOneWidget);
    expect(labelled('Preparing, now'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(labelled('Out for delivery, not yet'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('4:00 – 6:00 PM'), findsOneWidget);
  });

  testWidgets('a new order reloads the list', (tester) async {
    api.orders = [];
    await openOrders(tester);
    expect(find.text('No orders yet'), findsOneWidget);

    api.orders = [orderJson()];
    OrderApi.ordersChanged.value++;
    await tester.pumpAndSettle();
    expect(find.text('ORD-20261219-001'), findsOneWidget);

    // From the empty list, "Browse fresh picks" opens the shop.
    api.orders = [];
    OrderApi.ordersChanged.value++;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Browse fresh picks'));
    await tester.pumpAndSettle();
    expect(find.text("What's fresh today?"), findsOneWidget);
  });

  testWidgets('a failed load can be tried again', (tester) async {
    api.fail = true;
    await openOrders(tester);
    expect(find.text('Could not load your orders'), findsOneWidget);

    api.fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('ORD-20261219-001'), findsOneWidget);
  });

  testWidgets('guests are asked to sign in', (tester) async {
    await resetSession();
    await openOrders(tester);
    expect(find.text('Sign in to see your orders'), findsOneWidget);
    expect(api.listCalls, 0);
  });

  testWidgets('fits a small phone', (tester) async {
    await openOrders(tester, smallPhone);
    await scrollTo(tester, card('ORD-20261202-001'));
    await tester.tap(card('ORD-20261202-001'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
