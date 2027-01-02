import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/data/favorites.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/account_screen.dart';
import 'package:farmyerng/screens/choose_account_screen.dart';
import 'package:farmyerng/screens/favorites_screen.dart';
import 'package:farmyerng/screens/home_screen.dart';
import 'package:farmyerng/screens/orders_screen.dart';
import 'package:farmyerng/screens/product_detail_screen.dart';
import 'package:farmyerng/widgets/customer_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CartStore.instance = CartStore();
    FavoritesStore.instance = FavoritesStore();
    AuthSession.instance.store = MemoryTokenStore();
  });
  tearDown(resetSession);

  void save(List<String> ids) =>
      SharedPreferences.setMockInitialValues({'favorites_v1': ids});

  Future<void> openApp(
    WidgetTester tester, {
    Size size = largePhone,
    CatalogApi? api,
  }) async {
    usePhone(tester, size);
    await tester.pumpWidget(FarmYerngApp(api: api ?? fakeApi()));
    await tester.pumpAndSettle();
  }

  Future<void> openFavorites(WidgetTester tester) async {
    await tapText(tester, 'Profile');
    await tapText(tester, 'Favorites');
  }

  Future<void> signIn({String? phone, String? email}) =>
      AuthSession.instance.signIn(
        token: 't',
        user: AuthUser(id: 1, name: 'Dara Sok', phone: phone, email: email),
      );

  group('Home', () {
    testWidgets('Shop now shows the fruits; See all shows everything', (
      tester,
    ) async {
      await openApp(tester);
      await tapText(tester, 'Shop now');
      expect(find.text('Sweet mango'), findsOneWidget);
      expect(find.text('Jasmine rice'), findsNothing);

      await tapText(tester, 'See all');
      expect(find.text('Sweet mango'), findsOneWidget);
      expect(find.text('Jasmine rice'), findsOneWidget);
    });

    testWidgets('Discover shops scrolls to the farms', (tester) async {
      await openApp(tester, size: smallPhone);
      final farms = find.text('Farmers near you');
      final before = tester.getTopLeft(farms).dy;
      await tapText(tester, 'Discover shops');
      expect(tester.getTopLeft(farms).dy, lessThan(before));
      expect(tester.getTopLeft(farms).dy, lessThan(smallPhone.height));
    });

    testWidgets('buttons for unbuilt pages say so', (tester) async {
      await openApp(tester);
      for (final (label, message) in [
        ('Messages', 'Chat with farmers is coming soon.'),
      ]) {
        await tester.tap(
          find.descendant(
            of: find.byType(HomeScreen),
            matching: labelled(label),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(message), findsOneWidget);
      }
    });
  });

  group('Favorite', () {
    testWidgets('shows saved products, newest first, and opens them', (
      tester,
    ) async {
      save(['1', '2']);
      await openApp(tester);
      await openFavorites(tester);

      expect(find.byType(FavoritesScreen), findsOneWidget);
      expect(find.text('2 items'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Jasmine rice')).dx,
        lessThan(tester.getTopLeft(find.text('Sweet mango')).dx),
      );
      expect(
        tester.widget<CustomerNavBar>(find.byType(CustomerNavBar)).selected,
        isNull,
      );

      await tapText(tester, 'Sweet mango');
      expect(find.byType(ProductDetailScreen), findsOneWidget);
    });

    testWidgets('+ adds to the cart and the heart removes the card', (
      tester,
    ) async {
      save(['1', '2']);
      await openApp(tester);
      await openFavorites(tester);

      await tester.tap(labelled('Add Sweet mango to cart').last);
      await tester.pumpAndSettle();
      expect(CartStore.instance.quantityOf('1'), 1);

      await tester.tap(labelled('Save Sweet mango to favorites'));
      await tester.pumpAndSettle();
      expect(find.text('Sweet mango'), findsNothing);
      expect(find.text('1 item'), findsOneWidget);
    });

    testWidgets('leaves out products that are gone', (tester) async {
      save(['1', '99']);
      await openApp(tester, api: _without99());
      await openFavorites(tester);
      expect(find.text('1 item'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty: sends the customer to the shop', (tester) async {
      await openApp(tester);
      await openFavorites(tester);
      expect(find.text('No favorites yet'), findsOneWidget);
      await tapText(tester, 'Browse fresh picks');
      expect(find.text("What's fresh today?"), findsOneWidget);
    });

    testWidgets('offline: says so and can try again', (tester) async {
      save(['1']);
      await openApp(tester, api: fakeApi(fail: true));
      await openFavorites(tester);
      expect(find.text('Could not load your favorites'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('back returns to Profile', (tester) async {
      await openApp(tester);
      await openFavorites(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(find.byType(FavoritesScreen), findsNothing);
    });
  });

  group('Profile', () {
    testWidgets('shows the account and every menu row', (tester) async {
      await signIn(phone: '+85512345678');
      await openApp(tester);
      await tapText(tester, 'Profile');
      expect(find.text('Dara Sok'), findsOneWidget);
      expect(find.text('+855 12 345 678'), findsOneWidget);
      for (final row in [
        'My orders',
        'Favorites',
        'Notifications',
        'Delivery addresses',
        'Payment methods',
        'Invoices and payments',
        'Language',
        'Password and security',
        'Settings',
        'Help and support',
        'Log out',
      ]) {
        expect(find.text(row), findsOneWidget, reason: row);
      }
    });

    testWidgets('My orders opens the Orders tab', (tester) async {
      await openApp(tester);
      await tapText(tester, 'Profile');
      await tapText(tester, 'My orders');
      expect(find.byType(OrdersScreen), findsOneWidget);
    });

    testWidgets('guests get Sign in, not Log out', (tester) async {
      await openApp(tester);
      await tapText(tester, 'Profile');
      expect(find.text('Guest'), findsOneWidget);
      expect(find.text('Log out'), findsNothing);
      await tapText(tester, 'Sign in');
      expect(find.byType(ChooseAccountTypeScreen), findsOneWidget);
    });
  });

  testWidgets('all four fit a small phone with larger text', (tester) async {
    save(['1', '2']);
    await signIn(email: 'a.very.long.address.for.a.small.phone@example.com');
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(tester, size: smallPhone);
    expect(tester.takeException(), isNull);
    final add = labelled('Add Sweet mango to cart').first;
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tapText(tester, 'Cart');
    expect(find.text('Your items'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await openFavorites(tester);
    expect(find.text('2 items'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// [fakeApi], where product 99 is no longer for sale.
CatalogApi _without99() => CatalogApi(
  client: MockClient((request) async {
    final last = request.url.pathSegments.last;
    if (last == '99') return http.Response('{}', 404);
    return http.Response(switch (last) {
      'products' => '{"data":[{"id":1,"name":"Sweet mango","price":1.5}]}',
      _ => '{"data":[]}',
    }, 200);
  }),
);
