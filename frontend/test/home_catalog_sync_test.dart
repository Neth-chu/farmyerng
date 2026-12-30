import 'dart:convert';

import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/data/models.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/home_screen.dart';
import 'package:farmyerng/theme/brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late String productName;
  late String categoryName;
  late CatalogApi api;
  late int requests;

  setUp(() {
    productName = 'Farmer mango';
    categoryName = 'Fruit';
    requests = 0;
    api = CatalogApi(
      client: MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({
            'data': switch (request.url.pathSegments.last) {
              'products' => [
                {
                  'id': 1,
                  'name': productName,
                  'price': 2.5,
                  'category': 'fruit',
                  'farm': 'Local farm',
                },
              ],
              'categories' => [
                {'id': 'fruit', 'label': categoryName, 'emoji': ''},
              ],
              _ => [],
            },
          }),
          200,
        );
      }),
    );
  });
  tearDown(() => api.close());

  testWidgets('returning to Home reads farmer and admin changes', (
    tester,
  ) async {
    await tester.pumpWidget(FarmYerngApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('Farmer mango'), findsOneWidget);
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    productName = 'Updated mango';
    categoryName = 'Fresh fruit';
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    expect(find.text('Updated mango'), findsOneWidget);
    expect(find.text('Fresh fruit'), findsOneWidget);
    expect(find.text('Farmer mango'), findsNothing);
    expect(requests, 6);
  });

  testWidgets(
    'app resume refreshes visible home and pull-to-refresh also updates it',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Scaffold(body: HomeScreen(api: api)),
        ),
      );
      await tester.pumpAndSettle();
      productName = 'New harvest';
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('New harvest'), findsOneWidget);
      categoryName = 'Seasonal fruit';
      final refresh = tester
          .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
          .show();
      await tester.pumpAndSettle();
      await refresh;
      expect(find.text('Seasonal fruit'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('uploaded product photo survives parsing and cart serialization', () {
    final product = Product.fromJson({
      'id': 8,
      'photo': 'https://example.test/storage/mango.jpg',
    });
    expect(product.photo, 'https://example.test/storage/mango.jpg');
    expect(Product.fromJson(product.toJson()).photo, product.photo);
  });
}
