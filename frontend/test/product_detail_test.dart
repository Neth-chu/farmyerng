import 'dart:convert';

import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/data/favorites.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/checkout_screen.dart';
import 'package:farmyerng/screens/product_detail_screen.dart';
import 'package:farmyerng/theme/brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cart_test.dart' show product;
import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi, productDetailJson;

/// GET /products/{id} answering with [detail], or [status] when set.
CatalogApi detailApi(Map<String, dynamic> detail, {int? status}) {
  var calls = 0;
  return CatalogApi(
    client: MockClient((request) async {
      calls++;
      if (status != null && calls == 1) return http.Response('{}', status);
      return http.Response.bytes(
        utf8.encode(jsonEncode({'data': detail})),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CartStore.instance = CartStore();
    FavoritesStore.instance = FavoritesStore();
    AuthSession.instance.store = MemoryTokenStore();
  });

  tearDown(resetSession);

  Future<void> openDetail(
    WidgetTester tester,
    CatalogApi api, {
    Size size = largePhone,
  }) async {
    usePhone(tester, size);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: ProductDetailScreen(
          product: product('1', 'Sweet mango', deliveryFee: 1),
          related: [product('2', 'Jasmine rice', price: 1.2)],
          api: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('tapping a product on Home opens its detail', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    await tester.tap(find.text('Sweet mango').first);
    await tester.pumpAndSettle();

    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(find.text('Quantity (kg)'), findsOneWidget);
    expect(find.text('Total for 1 kg'), findsOneWidget);

    await tester.tap(labelled('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsNothing);
  });

  testWidgets('shows what the farmer shared', (tester) async {
    await openDetail(tester, detailApi(productDetailJson()));

    for (final text in [
      'Fruits',
      'Sweet, juicy mangoes picked this morning.',
      'Keo Romeat',
      'Kien Svay, Kandal',
      '25 kg',
      'Grade A',
      'Organic',
      'Shared by the farmer. Not checked by FarmYerng.',
      'Sokha Farm',
      'Kandal',
      '\$1.00',
      'Same day',
      'Phnom Penh, Kandal',
      'Sokha Farm gate',
      'Report this product',
      'You may also like',
      'Jasmine rice',
    ]) {
      expect(find.text(text, skipOffstage: false), findsWidgets, reason: text);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('quantity changes the total and goes into the cart', (
    tester,
  ) async {
    await openDetail(tester, detailApi(productDetailJson()));

    for (var i = 0; i < 2; i++) {
      await tester.tap(labelled('Add one Sweet mango'));
      await tester.pump();
    }
    expect(find.text('Total for 3 kg'), findsOneWidget);
    expect(find.text('\$4.50'), findsOneWidget);

    await tester.tap(labelled('Remove one Sweet mango'));
    await tester.pump();
    expect(find.text('Total for 2 kg'), findsOneWidget);

    await tester.tap(find.text('Add to cart'));
    await tester.pump();
    expect(CartStore.instance.quantityOf('1'), 2);
    expect(find.text('2 kg of Sweet mango added to your cart.'), findsOne);
  });

  testWidgets('quantity stops at what the farm has', (tester) async {
    await openDetail(tester, detailApi(productDetailJson(stock: 2)));

    for (var i = 0; i < 4; i++) {
      await tester.tap(labelled('Add one Sweet mango'));
      await tester.pump();
    }
    expect(find.text('Total for 2 kg'), findsOneWidget);
  });

  testWidgets('sold-out products cannot be bought', (tester) async {
    await openDetail(tester, detailApi(productDetailJson(stock: 0)));

    expect(find.text('Out of stock'), findsOneWidget);
    expect(find.text('Sold out', skipOffstage: false), findsOneWidget);
    final add = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Add to cart'),
    );
    final buy = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Buy now'),
    );
    expect(add.onPressed, isNull);
    expect(buy.onPressed, isNull);
  });

  testWidgets('Buy now asks guests to sign in', (tester) async {
    await openDetail(tester, detailApi(productDetailJson()));

    await tester.tap(find.text('Buy now'));
    await tester.pump();
    expect(find.text('Sign in to buy. Your cart is saved.'), findsOneWidget);
    expect(CartStore.instance.isEmpty, isTrue);
  });

  testWidgets('Buy now puts it in the cart and opens checkout', (tester) async {
    await AuthSession.instance.signIn(
      token: 'customer-token',
      user: const AuthUser(id: 7, name: 'Dara Sok', phone: '+85512345678'),
      remember: false,
    );
    await openDetail(tester, detailApi(productDetailJson()));

    await tester.tap(labelled('Add one Sweet mango'));
    await tester.pump();
    await tester.tap(find.text('Buy now'));
    await tester.pumpAndSettle();

    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(CartStore.instance.quantityOf('1'), 2);
  });

  testWidgets('a failed load can be retried', (tester) async {
    await openDetail(tester, detailApi(productDetailJson(), status: 500));

    expect(find.text('Server error (500).'), findsOneWidget);
    expect(find.text('Keo Romeat'), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Server error (500).'), findsNothing);
    expect(find.text('Keo Romeat'), findsOneWidget);
  });

  testWidgets('several photos get thumbnails', (tester) async {
    await openDetail(
      tester,
      detailApi(productDetailJson(photos: ['a.jpg', 'b.jpg', 'c.jpg'])),
    );

    expect(find.text('1 of 3'), findsOneWidget);
    await tester.tap(labelled('Photo 3'));
    await tester.pump();
    expect(find.text('3 of 3'), findsOneWidget);
  });

  /// The detail with the parts the API does not send yet.
  Map<String, dynamic> reviewedJson() {
    String ago(int days) =>
        DateTime.now().subtract(Duration(days: days)).toIso8601String();
    return {
      ...productDetailJson(),
      'distance_km': 3.2,
      'storage': 'Cool, dry place',
      'rating': 4.8,
      'review_count': 24,
      'reviews': [
        {
          'name': 'Sophea',
          'rating': 5,
          'comment': 'Very sweet and ripe.',
          'created_at': ago(2),
        },
        {
          'name': 'Vannak',
          'rating': 4,
          'comment': 'One was a little soft.',
          'created_at': ago(7),
        },
        {'name': 'Dara', 'rating': 5, 'created_at': ago(60)},
      ],
    };
  }

  testWidgets('the heart saves the product on this phone', (tester) async {
    SharedPreferences.setMockInitialValues({
      'favorites_v1': ['9'],
    });
    await openDetail(tester, detailApi(productDetailJson()));

    await tester.tap(labelled('Save Sweet mango to favorites'));
    await tester.pumpAndSettle();
    expect(FavoritesStore.instance.contains('1'), isTrue);

    final reopened = FavoritesStore();
    await reopened.load();
    expect(reopened.contains('1'), isTrue);
    expect(reopened.contains('9'), isTrue);

    await tester.tap(labelled('Save Sweet mango to favorites'));
    await tester.pumpAndSettle();
    expect(FavoritesStore.instance.contains('1'), isFalse);
  });

  testWidgets('back and the heart stay on top while scrolling', (tester) async {
    await openDetail(tester, detailApi(productDetailJson()));
    final title = find.byKey(const ValueKey('header title'));
    final back = tester.getRect(labelled('Back'));
    final heart = tester.getRect(labelled('Save Sweet mango to favorites'));
    final scroll = find.byType(SingleChildScrollView);
    expect(title, findsNothing);

    await tester.drag(scroll, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    expect(tester.getRect(labelled('Back')), back);
    expect(tester.getRect(labelled('Save Sweet mango to favorites')), heart);
    await tester.tap(labelled('Save Sweet mango to favorites'));
    await tester.pumpAndSettle();
    expect(FavoritesStore.instance.contains('1'), isTrue);

    await tester.drag(scroll, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
  });

  testWidgets('no rating or reviews are shown without any', (tester) async {
    await openDetail(tester, detailApi(productDetailJson()));
    expect(find.text('Customer reviews', skipOffstage: false), findsNothing);
    expect(find.textContaining('reviews)'), findsNothing);
  });

  testWidgets('shows the rating and customer reviews', (tester) async {
    await openDetail(tester, detailApi(reviewedJson()));

    for (final text in [
      '4.8',
      '(24 reviews)',
      'Cool, dry place',
      '3.2 km away',
      'Sophea',
      '2 days ago',
      'Vannak',
      '1 week ago',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Dara'), findsNothing);

    await tapText(tester, 'See all');
    expect(find.text('Dara'), findsOneWidget);
    expect(find.text('Show less'), findsOneWidget);
  });

  testWidgets('reviews fit a small phone', (tester) async {
    await openDetail(tester, detailApi(reviewedJson()), size: smallPhone);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a small phone', (tester) async {
    await openDetail(tester, detailApi(productDetailJson()), size: smallPhone);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
