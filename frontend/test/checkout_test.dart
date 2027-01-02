import 'dart:convert';

import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/order_api.dart';
import 'package:farmyerng/data/payway_api.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/cart_screen.dart';
import 'package:farmyerng/screens/checkout_screen.dart';
import 'package:farmyerng/screens/invoices/payment_success_screen.dart';
import 'package:farmyerng/screens/order_placed_screen.dart';
import 'package:farmyerng/screens/payway_payment_screen.dart';
import 'package:farmyerng/theme/brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cart_test.dart' show product;
import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi;

class _MissingPaymentImages extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) {
    if (key.startsWith('assets/images/payments/')) {
      return Future.error(FlutterError('Missing payment image: $key'));
    }
    return rootBundle.load(key);
  }
}

/// Stands in for POST /api/v1/orders.
class FakeOrders {
  final requests = <Map<String, dynamic>>[];
  String? token;

  /// A 422 message to refuse the next order with.
  String? refuse;

  late final client = MockClient((request) async {
    if (request.url.path != '/api/v1/orders' || request.method != 'POST') {
      return http.Response('{}', 404);
    }
    token = request.headers['Authorization'];
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    requests.add(body);
    if (refuse != null) {
      return http.Response(
        jsonEncode({
          'message': refuse,
          'errors': {
            'items': [refuse],
          },
        }),
        422,
        headers: {'content-type': 'application/json'},
      );
    }
    final address = body['address'] as Map<String, dynamic>;
    return http.Response(
      jsonEncode({
        'data': {
          'id': 1,
          'number': 'ORD-20261227-001',
          'status': 'placed',
          'payment': {'method': body['payment_method'], 'status': 'unpaid'},
          'address': address,
          'delivery': {'date': '2026-12-27', 'window': '4:00 – 6:00 PM'},
          'subtotal': 4.2,
          'delivery_fee': 1.0,
          'total': 5.2,
        },
      }),
      201,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}

/// Stands in for the PayWay endpoints. [status] is what the next check returns.
class FakePayway {
  FakePayway({this.methods = const []});

  final List<String> methods;

  /// How many times loading the methods fails first.
  int methodFailures = 0;
  final starts = <Map<String, dynamic>>[];
  String status = 'pending';
  String? refuse;

  /// The backend's local test mode.
  bool testMode = false;

  /// Bakong KHQR without PayWay.
  bool bakong = false;

  late final client = MockClient((request) async {
    http.Response json(Object body, [int code = 200]) => http.Response(
      jsonEncode(body),
      code,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    final path = request.url.path;
    if (path.endsWith('/payway/methods')) {
      if (methodFailures > 0) {
        methodFailures--;
        return json({'message': 'Server error'}, 500);
      }
      return json({
        'data': {'methods': methods},
      });
    }
    if (path.endsWith('/payway/payments/9/test-pay')) {
      status = 'paid';
    } else if (request.method == 'POST') {
      starts.add(jsonDecode(request.body) as Map<String, dynamic>);
      if (refuse != null) return json({'message': refuse}, 503);
    }
    final method = starts.last['payment_method'];
    return json({
      'data': {
        'id': 9,
        'status': status,
        'method': method,
        'aba_play_store': 'https://play.google.com/store/apps/details?id=aba',
        'amount': 5.2,
        'is_test': testMode,
        'provider': bakong ? 'bakong' : 'payway',
        'qr_string': bakong ? '00020101021230290009farm@aclb' : null,
        'merchant_name': bakong ? 'FarmYerng' : null,
        'currency': 'USD',
        'expires_at': DateTime.now()
            .add(const Duration(minutes: 6))
            .toUtc()
            .toIso8601String(),
        'qr_image': method == 'card' || bakong
            ? null
            : 'data:image/png;base64,${base64Encode(tinyPng)}',
        'aba_deeplink': method == 'card' || bakong
            ? null
            : 'abamobilebank://pay',
        'checkout_url': '/api/v1/payway/checkout/9?signature=x',
        'order': status == 'paid'
            ? {
                'number': 'ORD-20261229-001',
                'payment': {'method': method, 'status': 'paid'},
                'address': starts.last['address'],
                'total': 5.2,
              }
            : null,
      },
    });
  });
}

void main() {
  late FakeOrders orders;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CartStore.instance = CartStore()
      ..add(product('1', 'Sweet mango', deliveryFee: 1), quantity: 2)
      ..add(product('2', 'Jasmine rice', price: 1.2));
    orders = FakeOrders();
    OrderApi.instance = OrderApi(client: orders.client);
    PaywayApi.instance = PaywayApi(client: FakePayway().client);
    AuthSession.instance.store = MemoryTokenStore();
    await AuthSession.instance.signIn(
      token: 'customer-token',
      user: const AuthUser(id: 7, name: 'Dara Sok', phone: '+85512345678'),
      remember: false,
    );
  });

  tearDown(resetSession);

  Future<void> tapLabelled(WidgetTester tester, String label) async {
    await tester.ensureVisible(labelled(label).first);
    await tester.pumpAndSettle();
    await tester.tap(labelled(label).first);
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder, Type screen) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find
          .descendant(
            of: find.byType(screen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  /// Opens the app, goes to Cart and taps Checkout.
  Future<void> openCheckout(
    WidgetTester tester, [
    Size size = largePhone,
  ]) async {
    usePhone(tester, size);
    await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await tapLabelled(tester, 'Cart');
    await scrollTo(tester, find.text('Checkout'), CartScreen);
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
  }

  Future<void> tapPay(WidgetTester tester) async {
    await scrollTo(tester, find.text('Pay \$5.20'), CheckoutScreen);
    await tester.tap(find.text('Pay \$5.20'));
    await tester.pumpAndSettle();
  }

  Future<void> fillAddress(WidgetTester tester) async {
    expect(find.text('Delivery address'), findsWidgets);
    await tester.enterText(field(0), 'Street 271, Phnom Penh');
    expect(
      tester.widget<TextField>(field(1)).controller!.text,
      '+85512345678',
      reason: 'the phone starts as the account phone',
    );
    await tester.tap(find.text('Save address'));
    await tester.pumpAndSettle();
  }

  testWidgets('a customer places a cash on delivery order', (tester) async {
    await openCheckout(tester);
    expect(find.text('Confirm your delivery and payment.'), findsOneWidget);
    expect(find.text('Add delivery address'), findsOneWidget);
    expect(find.text('\$4.20'), findsOneWidget, reason: 'subtotal');
    expect(find.text('\$1.00'), findsOneWidget, reason: 'delivery');

    // No address yet: Pay asks for one first.
    await tapPay(tester);
    await fillAddress(tester);
    expect(find.text('Street 271, Phnom Penh'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);

    await tapPay(tester);
    expect(find.text('Pay with cash on delivery?'), findsOneWidget);
    expect(
      find.text(
        'Have \$5.20 ready when your order arrives today, 4:00 – 6:00 PM.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();

    expect(orders.token, 'Bearer customer-token');
    expect(orders.requests.single, {
      'payment_method': 'cash',
      'delivery_slot': 'today',
      'address': {
        'label': 'Home',
        'line': 'Street 271, Phnom Penh',
        'phone': '+85512345678',
      },
      'items': [
        {'product_id': 1, 'quantity': 2},
        {'product_id': 2, 'quantity': 1},
      ],
    });

    expect(find.byType(OrderPlacedScreen), findsOneWidget);
    expect(find.text('Order placed!'), findsOneWidget);
    expect(find.text('ORD-20261227-001'), findsOneWidget);
    expect(find.text('Today, 4:00 – 6:00 PM'), findsOneWidget);
    expect(find.text('Cash on delivery'), findsOneWidget);
    expect(find.text('To pay on delivery'), findsOneWidget);
    expect(CartStore.instance.isEmpty, isTrue);

    await tester.tap(find.text('Back to home'));
    await tester.pumpAndSettle();
    expect(find.text("What's fresh today?"), findsOneWidget);
  });

  testWidgets('the address is remembered for the next checkout', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'delivery_address_v1': jsonEncode({
        'label': 'Work',
        'line': 'Street 51, Phnom Penh',
        'phone': '+855 98 765 432',
      }),
    });
    await openCheckout(tester);

    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Street 51, Phnom Penh'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);

    // Tomorrow's window goes to the server and into the cash sheet.
    await tapLabelled(tester, 'Tomorrow, 8:00 – 10:00 AM');
    await tapPay(tester);
    expect(
      find.textContaining('arrives tomorrow, 8:00 – 10:00 AM.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();
    expect(orders.requests.single['delivery_slot'], 'tomorrow');
    expect(
      (orders.requests.single['address'] as Map)['line'],
      'Street 51, Phnom Penh',
    );
  });

  testWidgets('the address sheet checks the street and phone', (tester) async {
    await openCheckout(tester);
    await tapLabelled(tester, 'Add delivery address');
    await tester.enterText(field(1), '12');
    await tester.tap(find.text('Save address'));
    await tester.pumpAndSettle();

    expect(find.text('Enter the street and city.'), findsOneWidget);
    expect(
      find.text('Enter a phone number the driver can call.'),
      findsOneWidget,
    );
    expect(find.text('Save address'), findsOneWidget, reason: 'still open');
  });

  testWidgets('online payments are unavailable when PayWay is off', (
    tester,
  ) async {
    await openCheckout(tester);
    expect(find.text('Unavailable'), findsNWidgets(2));
    expect(find.text('Bakong KHQR'), findsNothing);
    await scrollTo(tester, find.text('More payment options'), CheckoutScreen);
    await tester.tap(find.text('More payment options'));
    await tester.pumpAndSettle();
    expect(find.text('Unavailable'), findsNWidgets(5));

    await tapLabelled(tester, 'ABA KHQR. Not available');
    expect(
      find.text(
        'ABA KHQR is not available right now. Pay with cash on delivery instead.',
      ),
      findsOneWidget,
    );
    final cash = tester.getSemantics(
      labelled('Cash on delivery. Pay in cash when your order arrives'),
    );
    expect(cash.flagsCollection.isSelected, isTrue);
  });

  FakePayway usePayway() {
    SharedPreferences.setMockInitialValues({
      'delivery_address_v1': jsonEncode({
        'label': 'Home',
        'line': 'Street 271, Phnom Penh',
        'phone': '+85512345678',
      }),
    });
    final payway = FakePayway(
      methods: ['aba_pay', 'aba_khqr', 'bakong_khqr', 'card'],
    );
    PaywayApi.instance = PaywayApi(client: payway.client);
    return payway;
  }

  const abaKhqr = 'ABA KHQR. Pay with ABA Mobile or any bank app';

  testWidgets('a KHQR payment places the order once PayWay confirms it', (
    tester,
  ) async {
    final payway = usePayway();
    await openCheckout(tester);
    await tapLabelled(tester, abaKhqr);
    await tapPay(tester);

    expect(find.byType(PaywayPaymentScreen), findsOneWidget);
    expect(find.text('Open ABA Mobile'), findsOneWidget);
    expect(find.text('Mark as paid (test)'), findsNothing);
    expect(find.byType(PaymentSuccessScreen), findsNothing);
    expect(CartStore.instance.isEmpty, isFalse, reason: 'not paid yet');
    expect(payway.starts.single['payment_method'], 'aba_khqr');
    expect(payway.starts.single['idempotency_key'], hasLength(48));

    payway.status = 'paid';
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentSuccessScreen), findsOneWidget);
    expect(find.text('ORD-20261229-001'), findsOneWidget);
    expect(find.text('Total paid'), findsOneWidget);
    expect(CartStore.instance.isEmpty, isTrue);
    expect(orders.requests, isEmpty, reason: 'PayWay places the order');
  });

  testWidgets('a test-mode payment is labelled and can be marked as paid', (
    tester,
  ) async {
    usePayway().testMode = true;
    await openCheckout(tester);
    await tapLabelled(tester, abaKhqr);
    await tapPay(tester);

    expect(find.text('TEST – not a real payment'), findsOneWidget);
    expect(find.text('Open ABA Mobile'), findsNothing);
    expect(find.text('Open secure checkout'), findsNothing);

    await scrollTo(
      tester,
      find.text('Mark as paid (test)'),
      PaywayPaymentScreen,
    );
    await tester.tap(find.text('Mark as paid (test)'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentSuccessScreen), findsOneWidget);
    expect(CartStore.instance.isEmpty, isTrue);
  });

  const abaPay = 'ABA PAY. Opens ABA Mobile to pay';

  List<String> recordLaunches({bool opens = true}) {
    final launched = <String>[];
    final original = PaywayPaymentScreen.launcher;
    PaywayPaymentScreen.launcher = (uri) async {
      launched.add('$uri');
      return opens || uri.scheme == 'https';
    };
    addTearDown(() => PaywayPaymentScreen.launcher = original);
    return launched;
  }

  testWidgets('ABA PAY opens ABA Mobile once, then waits for PayWay', (
    tester,
  ) async {
    final launched = recordLaunches();
    final payway = usePayway();
    await openCheckout(tester);
    await tapLabelled(tester, abaPay);
    await tapPay(tester);

    expect(payway.starts.single['payment_method'], 'aba_pay');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(launched, ['abamobilebank://pay']);
    expect(find.text('Get ABA Mobile'), findsNothing);
    expect(find.byType(PaymentSuccessScreen), findsNothing);

    payway.status = 'paid';
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(PaymentSuccessScreen), findsOneWidget);
  });

  testWidgets('without ABA Mobile, ABA PAY offers the store', (tester) async {
    final launched = recordLaunches(opens: false);
    usePayway();
    await openCheckout(tester);
    await tapLabelled(tester, abaPay);
    await tapPay(tester);

    await scrollTo(tester, find.text('Get ABA Mobile'), PaywayPaymentScreen);
    await tester.tap(find.text('Get ABA Mobile'));
    await tester.pumpAndSettle();
    expect(launched.last, startsWith('https://play.google.com/'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bakong KHQR draws its own QR and waits for Bakong', (
    tester,
  ) async {
    final payway = usePayway()..bakong = true;
    await openCheckout(tester);
    await tapLabelled(
      tester,
      'Bakong KHQR. Pay with Bakong or any KHQR bank app',
    );
    await tapPay(tester);

    expect(payway.starts.single['payment_method'], 'bakong_khqr');
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('Pay to FarmYerng'), findsOneWidget);
    expect(find.text('Open secure checkout'), findsNothing);
    expect(tester.takeException(), isNull);

    payway.status = 'paid';
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(PaymentSuccessScreen), findsOneWidget);
  });

  testWidgets('tapping a method whose first load failed selects it', (
    tester,
  ) async {
    usePayway().methodFailures = 1;
    await openCheckout(tester);
    expect(find.text('Unavailable'), findsNWidgets(2));

    await tapLabelled(tester, 'ABA KHQR. Not available');

    expect(find.byType(SnackBar), findsNothing);
    expect(
      tester.getSemantics(labelled(abaKhqr)).flagsCollection.isSelected,
      isTrue,
    );
  });

  testWidgets('leaving an unpaid payment keeps the cart and reuses it', (
    tester,
  ) async {
    final payway = usePayway();
    await openCheckout(tester);
    await tapLabelled(tester, abaKhqr);
    await tapPay(tester);
    await tapLabelled(tester, 'Back to checkout');

    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(CartStore.instance.isEmpty, isFalse);

    await tapPay(tester);
    expect(payway.starts, hasLength(2));
    expect(
      payway.starts[1]['idempotency_key'],
      payway.starts[0]['idempotency_key'],
    );
  });

  testWidgets('an expired payment asks the customer to start again', (
    tester,
  ) async {
    final payway = usePayway()..status = 'expired';
    await openCheckout(tester);
    await tapLabelled(tester, abaKhqr);
    await tapPay(tester);

    expect(
      find.text('This payment expired. Return to checkout to try again.'),
      findsOneWidget,
    );
    expect(find.text('Open secure checkout'), findsNothing);

    await tapLabelled(tester, 'Back to checkout');
    await tapPay(tester);
    expect(
      payway.starts[1]['idempotency_key'],
      isNot(payway.starts[0]['idempotency_key']),
    );
  });

  testWidgets('cards pay on the hosted page, without a QR', (tester) async {
    usePayway();
    await openCheckout(tester);
    await scrollTo(tester, find.text('More payment options'), CheckoutScreen);
    await tester.tap(find.text('More payment options'));
    await tester.pumpAndSettle();
    await tapLabelled(
      tester,
      'Credit/Debit Card. Visa, Mastercard, UnionPay, JCB',
    );
    await tapPay(tester);

    expect(
      find.text('Open secure checkout to pay, then come back here.'),
      findsOneWidget,
    );
    expect(find.text('Open secure checkout'), findsOneWidget);
    expect(find.text('Open ABA Mobile'), findsNothing);
  });

  testWidgets('a PayWay outage shows why and keeps the cart', (tester) async {
    usePayway().refuse = 'PayWay is temporarily unavailable.';
    await openCheckout(tester);
    await tapLabelled(tester, abaKhqr);
    await tapPay(tester);

    expect(
      find.text('PayWay is temporarily unavailable.').hitTestable(),
      findsOneWidget,
      reason: 'visible without scrolling',
    );
    expect(find.byType(PaywayPaymentScreen), findsNothing);
    expect(CartStore.instance.isEmpty, isFalse);
  });

  testWidgets('choosing another way to pay keeps the customer on checkout', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'delivery_address_v1': jsonEncode({
        'label': 'Home',
        'line': 'Street 271, Phnom Penh',
        'phone': '+85512345678',
      }),
    });
    await openCheckout(tester);
    await tapPay(tester);
    await tester.tap(find.text('Choose another way to pay'));
    await tester.pumpAndSettle();

    expect(orders.requests, isEmpty);
    expect(find.byType(CheckoutScreen), findsOneWidget);
  });

  testWidgets('a refused order shows why and keeps the cart', (tester) async {
    SharedPreferences.setMockInitialValues({
      'delivery_address_v1': jsonEncode({
        'label': 'Home',
        'line': 'Street 271, Phnom Penh',
        'phone': '+85512345678',
      }),
    });
    orders.refuse = 'Only 1 kg of Sweet mango left.';
    await openCheckout(tester);
    await tapPay(tester);
    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();

    expect(find.text('Only 1 kg of Sweet mango left.'), findsOneWidget);
    expect(find.byType(OrderPlacedScreen), findsNothing);
    expect(CartStore.instance.count, 2);
  });

  testWidgets('back returns to the cart', (tester) async {
    await openCheckout(tester);
    await tapLabelled(tester, 'Back to cart');
    expect(find.byType(CheckoutScreen), findsNothing);
    expect(find.text('Your items'), findsOneWidget);
  });

  testWidgets('fits a small phone', (tester) async {
    await openCheckout(tester, smallPhone);
    expect(find.text('Pay \$5.20').hitTestable(), findsOneWidget);
    await scrollTo(tester, find.text('Pay \$5.20'), CheckoutScreen);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing payment images cannot expand cards off-screen', (
    tester,
  ) async {
    usePhone(tester, smallPhone);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: const CheckoutScreen(),
      ),
    );
    await tester.pumpAndSettle();
    final normalSize = tester.getSize(labelled('ABA KHQR. Not available'));
    PaintingBinding.instance.imageCache.clear();
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _MissingPaymentImages(),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const CheckoutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final aba = labelled('ABA KHQR. Not available');
    expect(tester.getSize(aba), normalSize);
    expect(tester.getSize(aba).width, lessThanOrEqualTo(smallPhone.width));
    expect(
      find.descendant(of: aba, matching: find.byIcon(Icons.payments_outlined)),
      findsOneWidget,
    );
    await scrollTo(tester, find.text('Pay \$5.20'), CheckoutScreen);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delivery cards animate on press and select the new window', (
    tester,
  ) async {
    await openCheckout(tester);
    final tomorrow = labelled('Tomorrow, 8:00 – 10:00 AM');
    final scale = find.descendant(
      of: tomorrow,
      matching: find.byType(ScaleTransition),
    );
    final gesture = await tester.startGesture(tester.getCenter(tomorrow));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<ScaleTransition>(scale).scale.value, lessThan(1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.widget<ScaleTransition>(scale).scale.value, 1);
    expect(tester.getSemantics(tomorrow).flagsCollection.isSelected, isTrue);
    expect(orders.requests, isEmpty);
    await tester.tap(tomorrow);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.widget<ScaleTransition>(scale).scale.value, lessThan(1));
    await tester.pumpAndSettle();
    expect(tester.widget<ScaleTransition>(scale).scale.value, 1);
  });
}
