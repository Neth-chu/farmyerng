import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/data/favorites.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/categories_screen.dart';
import 'package:farmyerng/screens/home_screen.dart';
import 'package:farmyerng/screens/product_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CartStore.instance = CartStore();
    FavoritesStore.instance = FavoritesStore();
  });

  /// Only what is on the Categories tab; Home stays built behind it.
  Finder here(Finder matching) =>
      find.descendant(of: find.byType(CategoriesScreen), matching: matching);

  Future<void> open(
    WidgetTester tester, {
    Size size = largePhone,
    CatalogApi? api,
  }) async {
    usePhone(tester, size);
    await tester.pumpWidget(FarmYerngApp(api: api ?? fakeApi()));
    await tester.pumpAndSettle();
    await tapText(tester, 'Categories');
  }

  testWidgets('shows each category with how many products it has', (
    tester,
  ) async {
    await open(tester);
    expect(labelled('Fruits, 1 product'), findsOneWidget);
    expect(labelled('Rice, 1 product'), findsOneWidget);
  });

  testWidgets('a category lists its products; chips switch category', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(labelled('Fruits, 1 product'));
    await tester.pumpAndSettle();
    expect(here(find.text('Sweet mango')), findsOneWidget);
    expect(here(find.text('Jasmine rice')), findsNothing);
    expect(here(find.text('1 product')), findsOneWidget);

    await tester.tap(here(find.text('Rice')));
    await tester.pumpAndSettle();
    expect(here(find.text('Jasmine rice')), findsOneWidget);
    expect(here(find.text('Sweet mango')), findsNothing);

    await tester.tap(here(find.text('All')));
    await tester.pumpAndSettle();
    expect(find.text('All products'), findsOneWidget);
    expect(here(find.text('2 products')), findsOneWidget);

    await tester.tap(here(find.text('Sweet mango')));
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsOneWidget);
  });

  testWidgets('the arrow, phone back and the tab return to Categories', (
    tester,
  ) async {
    await open(tester);
    for (final goBack in [
      () => tester.tap(labelled('Back')),
      () => tester.binding.handlePopRoute(),
      () => tester.tap(find.text('Categories').last),
    ]) {
      await tapText(tester, 'Browse all products');
      expect(find.text('All products'), findsOneWidget);
      await goBack();
      await tester.pumpAndSettle();
      expect(find.text('Browse all products'), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
    }
  });

  testWidgets('offline: says so and can try again', (tester) async {
    await open(tester, api: fakeApi(fail: true));
    expect(find.text('Could not load the products'), findsOneWidget);
    await tapText(tester, 'Try again');
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a small phone with larger text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: smallPhone);
    expect(tester.takeException(), isNull);
    await tapText(tester, 'Browse all products');
    expect(tester.takeException(), isNull);
  });
}
