import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/models.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/cart_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi;

Product product(
  String id,
  String name, {
  double price = 1.5,
  String unit = 'kg',
  String farm = 'Sokha Farm',
  String? farmerId = '1',
  double? deliveryFee,
}) => Product(
  id: id,
  name: name,
  emoji: '🥭',
  tint: const Color(0xFFFFF1CC),
  price: price,
  unit: unit,
  farm: farm,
  category: 'fruits',
  farmerId: farmerId,
  deliveryFee: deliveryFee,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CartStore.instance = CartStore();
  });

  group('CartStore', () {
    test('adds, counts and totals products', () {
      final cart = CartStore()
        ..add(product('1', 'Sweet mango'))
        ..add(product('1', 'Sweet mango'))
        ..add(product('2', 'Bok choy', price: 0.8, unit: 'bunch'));

      expect(cart.count, 2);
      expect(cart.quantityOf('1'), 2);
      expect(cart.subtotal, closeTo(3.8, 0.001));
    });

    test('each farm charges its highest delivery fee once', () {
      final cart = CartStore()
        ..add(product('1', 'Mango', deliveryFee: 1))
        ..add(product('2', 'Herbs', deliveryFee: 0.5))
        ..add(product('3', 'Rice', farmerId: '2', deliveryFee: 2))
        ..add(product('4', 'Chili', farmerId: '3'));

      expect(cart.delivery, 3);
      expect(cart.total, closeTo(cart.subtotal + 3, 0.001));
    });

    test('quantity 0 removes; restore puts it back', () {
      final cart = CartStore()
        ..add(product('1', 'Mango'))
        ..add(product('2', 'Rice'));
      final line = cart.lines.first;
      cart.setQuantity('1', 0);
      expect(cart.count, 1);
      cart.restore(line, 0);
      expect(cart.lines.first.product.name, 'Mango');
    });

    test('the cart is saved and read back', () async {
      CartStore()
        ..add(product('1', 'Sweet mango', deliveryFee: 1))
        ..add(product('1', 'Sweet mango', deliveryFee: 1));
      await Future<void>.delayed(Duration.zero);

      final again = CartStore();
      await again.load();
      expect(again.count, 1);
      expect(again.quantityOf('1'), 2);
      expect(again.lines.single.product.deliveryFee, 1);
      expect(again.lines.single.product.tint, const Color(0xFFFFF1CC));
    });
  });

  Future<void> openApp(WidgetTester tester) async {
    usePhone(tester);
    await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
    await tester.pumpAndSettle(const Duration(seconds: 3));
  }

  Future<void> tapLabelled(WidgetTester tester, String label) async {
    await tester.ensureVisible(labelled(label).first);
    await tester.pumpAndSettle();
    await tester.tap(labelled(label).first);
    await tester.pumpAndSettle();
  }

  testWidgets('+ on the home screen puts a product in the cart', (
    tester,
  ) async {
    await openApp(tester);

    await tapLabelled(tester, 'Add Sweet mango to cart');
    expect(find.text('Sweet mango added to your cart.'), findsOneWidget);
    await tapLabelled(tester, 'Add Sweet mango to cart');
    await tapLabelled(tester, 'Add Jasmine rice to cart');

    await tapLabelled(tester, 'Cart');
    expect(find.byType(CartScreen), findsOneWidget);
    expect(find.text('2 items'), findsOneWidget);
    expect(find.text('\$3.00'), findsOneWidget, reason: '2 × \$1.50');
    expect(find.text('\$4.20'), findsOneWidget, reason: 'subtotal');
    expect(find.text('\$1.00'), findsOneWidget, reason: 'Sokha Farm delivery');
    expect(find.text('\$5.20'), findsOneWidget, reason: 'total');
  });

  testWidgets('the stepper changes quantities and removes with undo', (
    tester,
  ) async {
    CartStore.instance
      ..add(product('1', 'Sweet mango'))
      ..add(product('2', 'Bok choy', price: 0.8, unit: 'bunch'));
    await openApp(tester);
    await tapLabelled(tester, 'Cart');

    await tapLabelled(tester, 'Add one Sweet mango');
    expect(find.text('\$3.00'), findsWidgets);
    await tapLabelled(tester, 'Remove one Sweet mango');
    await tapLabelled(tester, 'Remove Sweet mango');
    expect(find.text('Sweet mango'), findsNothing);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('Sweet mango removed from your cart.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Sweet mango'), findsWidgets);
    expect(find.text('2 items'), findsOneWidget);
  });

  testWidgets('delivery is free when no farm charges for it', (tester) async {
    CartStore.instance.add(product('1', 'Sweet mango'));
    await openApp(tester);
    await tapLabelled(tester, 'Cart');
    expect(find.text('Free'), findsOneWidget);
  });

  testWidgets('guests are asked to sign in before checkout', (tester) async {
    CartStore.instance.add(product('1', 'Sweet mango'));
    await openApp(tester);
    await tapLabelled(tester, 'Cart');
    await tester.scrollUntilVisible(
      find.text('Checkout'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(CartScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sign in to check out. Your cart is saved.'),
      findsOneWidget,
    );
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('an empty cart sends the customer to the shop', (tester) async {
    await openApp(tester);
    await tapLabelled(tester, 'Cart');

    expect(find.text('Your cart is empty'), findsOneWidget);
    await tester.tap(find.text('Browse fresh picks'));
    await tester.pumpAndSettle();
    expect(find.text("What's fresh today?"), findsOneWidget);
  });

  testWidgets('fits a small phone', (tester) async {
    CartStore.instance
      ..add(product('1', 'Keo Romeat mango from Kampot', price: 12.5))
      ..add(product('2', 'Bok choy', price: 0.8, unit: 'bunch'));
    await openApp(tester);
    usePhone(tester, smallPhone);
    await tapLabelled(tester, 'Cart');
    await tester.scrollUntilVisible(
      find.text('Checkout'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(CartScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
