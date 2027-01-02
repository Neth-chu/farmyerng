import 'dart:convert';

import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/account_screen.dart';
import 'package:farmyerng/screens/categories_screen.dart';
import 'package:farmyerng/widgets/customer_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/test_setup.dart';

/// Fake Laravel API returning the same JSON shape as /api/v1.
CatalogApi fakeApi({bool fail = false}) {
  return CatalogApi(
    client: MockClient((request) async {
      if (fail) return http.Response('oops', 500);
      final last = request.url.pathSegments.last;
      if (int.tryParse(last) != null) {
        final detail = productDetailJson(id: int.parse(last));
        return http.Response.bytes(
          utf8.encode(jsonEncode({'data': detail})),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      final data = switch (last) {
        'categories' => [
          {'id': 'fruits', 'label': 'Fruits', 'emoji': '🥭'},
          {'id': 'rice', 'label': 'Rice', 'emoji': '🌾'},
        ],
        'products' => [
          {
            'id': 1,
            'name': 'Sweet mango',
            'emoji': '🥭',
            'tint': '#FFF1CC',
            'price': 1.5,
            'unit': 'kg',
            'category': 'fruits',
            'farm': 'Sokha Farm',
            'farmer_id': 1,
            'delivery_fee': 1.0,
          },
          {
            'id': 2,
            'name': 'Jasmine rice',
            'emoji': '🌾',
            'tint': '#F6EBCF',
            'price': 1.2,
            'unit': 'kg',
            'category': 'rice',
            'farm': 'Battambang Co-op',
            'farmer_id': 2,
          },
        ],
        'farmers' => [
          {
            'id': 1,
            'name': 'Sokha Farm',
            'province': 'Kandal',
            'specialty': 'Mangoes & herbs',
            'emoji': '👩‍🌾',
            'rating': 4.9,
          },
        ],
        _ => <Object>[],
      };
      return http.Response.bytes(
        utf8.encode(jsonEncode({'data': data})),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
}

/// GET /products/{id}: Sweet mango with everything the farmer shared.
Map<String, dynamic> productDetailJson({
  int id = 1,
  num stock = 25,
  bool available = true,
  List<String> photos = const [],
}) => {
  'id': id,
  'name': id == 2 ? 'Jasmine rice' : 'Sweet mango',
  'emoji': id == 2 ? '🌾' : '🥭',
  'tint': '#FFF1CC',
  'price': id == 2 ? 1.2 : 1.5,
  'unit': 'kg',
  'category': id == 2 ? 'rice' : 'fruits',
  'farm': id == 2 ? 'Battambang Co-op' : 'Sokha Farm',
  'farmer_id': id,
  'delivery_fee': 1.0,
  'is_available': available,
  'photos': photos,
  'description': 'Sweet, juicy mangoes picked this morning.',
  'variety': 'Keo Romeat',
  'origin': 'Kien Svay, Kandal',
  'harvested_on': null,
  'stock': {'quantity': stock, 'unit': 'kg'},
  'min_order': 1,
  'quality_grade': 'A',
  'production_method': 'organic',
  'is_organic': true,
  'chemical_free': true,
  'delivery': true,
  'delivery_time': 'Same day',
  'delivery_areas': ['Phnom Penh', 'Kandal'],
  'farm_pickup': true,
  'pickup_location': 'Sokha Farm gate',
  'farm_province': 'Kandal',
};

void main() {
  testWidgets('pages do not stretch when pulled past the end', (tester) async {
    // What Android does by default.
    await tester.pumpWidget(MaterialApp(home: ListView()));
    expect(find.byType(StretchingOverscrollIndicator), findsOneWidget);

    usePhone(tester);
    await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
    await tester.pumpAndSettle();
    expect(find.byType(Scrollable), findsWidgets);
    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
  });

  testWidgets('home screen shows API products and opens Search', (
    tester,
  ) async {
    await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(find.text("What's fresh today?"), findsOneWidget);
    expect(find.text('Sweet mango'), findsOneWidget);
    expect(find.text('Fruits'), findsOneWidget);

    await tester.tap(labelled('Search').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'rice');
    await tester.pumpAndSettle();

    expect(find.text('Jasmine rice'), findsOneWidget);
    expect(find.text('Sweet mango'), findsNothing);
  });

  testWidgets('shows an error with retry when the API fails', (tester) async {
    await tester.pumpWidget(FarmYerngApp(api: fakeApi(fail: true)));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(find.text('Server error (500).'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('the floating navigation switches tabs', (tester) async {
    await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(find.byType(CustomerNavBar), findsOneWidget);
    for (final label in ['Home', 'Categories', 'Cart', 'Orders', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }

    await tester.tap(find.text('Categories').last);
    await tester.pumpAndSettle();
    expect(find.byType(CategoriesScreen), findsOneWidget);

    await tester.tap(find.text('Orders').last);
    await tester.pumpAndSettle();
    expect(find.text('Sign in to see your orders'), findsOneWidget);

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);
  });
}
