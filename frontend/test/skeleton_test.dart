import 'dart:async';

import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/data/farmer_api.dart';
import 'package:farmyerng/data/order_api.dart';
import 'package:farmyerng/data/payway_api.dart';
import 'package:farmyerng/screens/checkout_screen.dart';
import 'package:farmyerng/screens/farmer/my_products_screen.dart';
import 'package:farmyerng/screens/farmer/seller_dashboard_screen.dart';
import 'package:farmyerng/screens/home_screen.dart';
import 'package:farmyerng/screens/orders_screen.dart';
import 'package:farmyerng/screens/product_detail_screen.dart';
import 'package:farmyerng/theme/brand.dart';
import 'package:farmyerng/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cart_test.dart' show product;
import 'support/test_setup.dart';

void main() {
  /// Every request waits for this, then fails.
  late Completer<http.Response> answer;
  late MockClient client;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    answer = Completer();
    client = MockClient((_) => answer.future);
    OrderApi.instance = OrderApi(client: client);
    FarmerApi.instance = FarmerApi(client: client);
    PaywayApi.instance = PaywayApi(client: client);
    CartStore.instance = CartStore()..add(product('1', 'Sweet mango'));
    AuthSession.instance.store = MemoryTokenStore();
    await AuthSession.instance.signIn(
      token: 'token',
      user: const AuthUser(id: 7, name: 'Dara Sok', phone: '+85512345678'),
      remember: false,
    );
  });

  tearDown(resetSession);

  final screens = <String, Widget Function()>{
    'Home': () => HomeScreen(api: CatalogApi(client: client)),
    'Orders': () => const OrdersScreen(),
    'My products': () => const MyProductsScreen(),
    'Seller dashboard': () => const SellerDashboardScreen(),
    'Product details': () => ProductDetailScreen(
      product: product('1', 'Sweet mango'),
      api: CatalogApi(client: client),
    ),
    'Checkout ways to pay': () => const CheckoutScreen(),
  };

  for (final MapEntry(key: name, value: build) in screens.entries) {
    for (final size in [largePhone, smallPhone]) {
      testWidgets('$name shows a skeleton until data arrives '
          '(${size.width.round()} px)', (tester) async {
        usePhone(tester, size);
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(Brightness.light),
            home: Scaffold(body: build()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(Skeleton, skipOffstage: false), findsWidgets);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);

        answer.complete(http.Response('{}', 500));
        await tester.pumpAndSettle();
        expect(find.byType(Skeleton, skipOffstage: false), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the skeleton stays still when animations are off', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Skeleton(child: Bone(width: 40, height: 12)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Bone), findsOneWidget);
  });
}
