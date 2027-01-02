import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/data/favorites.dart';
import 'package:farmyerng/data/recent_searches.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/categories_screen.dart';
import 'package:farmyerng/screens/home_screen.dart';
import 'package:farmyerng/screens/product_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi;

void main() {
  void recent(List<String> terms) {
    SharedPreferences.setMockInitialValues({'recent_searches_v1': terms});
    RecentSearches.instance = RecentSearches();
  }

  setUp(() {
    recent([]);
    CartStore.instance = CartStore();
    FavoritesStore.instance = FavoritesStore();
  });

  Future<void> start(
    WidgetTester tester, {
    Size size = largePhone,
    CatalogApi? api,
  }) async {
    usePhone(tester, size);
    await tester.pumpWidget(FarmYerngApp(api: api ?? fakeApi()));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, {Size size = largePhone}) async {
    await start(tester, size: size);
    await tapText(tester, 'Categories');
    await tester.tap(labelled('Search'));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  test('recent searches: newest first, no repeats, five at most', () async {
    for (final t in ['a', 'Mango', 'b', ' ', 'c', 'd', 'mango', 'e']) {
      await RecentSearches.instance.add(t);
    }
    expect(RecentSearches.instance.terms, ['e', 'mango', 'd', 'c', 'b']);

    final again = RecentSearches();
    await again.load();
    expect(again.terms, ['e', 'mango', 'd', 'c', 'b']);
  });

  testWidgets('finds products by name, farm and category', (tester) async {
    await open(tester);
    for (final query in ['mango', 'sokha', 'FRUIT']) {
      await type(tester, query);
      expect(find.text('1 result for “$query”'), findsOneWidget);
      expect(find.text('Sweet mango'), findsOneWidget);
      expect(find.text('Jasmine rice'), findsNothing);
    }
    await type(tester, 'zzz');
    expect(find.text('No results for “zzz”'), findsOneWidget);
    await tapText(tester, 'Browse all products');
    expect(find.text('All products'), findsOneWidget);
  });

  testWidgets('a search is remembered and can be tapped again', (tester) async {
    await open(tester);
    expect(find.text('Recent searches'), findsNothing);
    await type(tester, 'Mango');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsOneWidget);
    await tapText(tester, 'Mango');
    expect(find.text('1 result for “Mango”'), findsOneWidget);
  });

  testWidgets('opening a result remembers the search', (tester) async {
    await open(tester);
    await type(tester, 'rice');
    await tapText(tester, 'Jasmine rice');
    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(RecentSearches.instance.terms, ['rice']);
  });

  testWidgets('Popular now shows ordered products and hides without any', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Popular now'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await start(
      tester,
      api: CatalogApi(
        client: MockClient((request) async {
          final products =
              request.url.pathSegments.last == 'products' &&
              request.url.queryParameters['sort'] != 'popular';
          return http.Response(
            products ? '{"data":[{"id":1,"name":"Mango"}]}' : '{"data":[]}',
            200,
          );
        }),
      ),
    );
    await tapText(tester, 'Categories');
    await tester.tap(labelled('Search'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Popular now'), findsNothing);
  });

  testWidgets('back: results, then Search, then Categories', (tester) async {
    await open(tester);
    await type(tester, 'mango');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Popular now'), findsOneWidget);
    await tester.tap(labelled('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Find fresh produce by type.'), findsOneWidget);
  });

  testWidgets('opened from Home, back returns to Home', (tester) async {
    await start(tester);
    await tester.tap(labelled('Search').first);
    await tester.pumpAndSettle();
    expect(find.byType(CategoriesScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(CategoriesScreen), findsNothing);
  });

  testWidgets('fits a small phone with larger text', (tester) async {
    recent(['a very long search for something that does not fit one line']);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: smallPhone);
    expect(find.text('Recent searches'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await type(tester, 'a');
    expect(tester.takeException(), isNull);
  });
}
