import 'package:farmyerng/screens/farmer/product_preview_screen.dart';
import 'package:farmyerng/screens/farmer/upload_product_screen.dart';
import 'package:farmyerng/widgets/seller/seller_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'farmer_dashboard_test.dart' show openFarmerHome;
import 'support/fake_auth_backend.dart';
import 'support/test_setup.dart';

void main() {
  late FakeAuthBackend backend;

  setUp(() {
    backend = setUpAuth();
    backend.addPhoneUser('+85512345678', 'Fresh2026!');
  });
  tearDown(resetSession);

  Future<void> openProducts(WidgetTester tester) async {
    await openFarmerHome(tester, backend);
    await tapText(tester, 'My Products');
  }

  Finder card(String name) => find.ancestor(
    of: find.text(name),
    matching: find.byWidgetPredicate(
      (w) => w is Container && w.padding == const EdgeInsets.all(12),
    ),
  );

  Future<void> openActions(WidgetTester tester, String name) async {
    final more = labelled('More options for $name');
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pumpAndSettle();
  }

  Future<void> tapAction(WidgetTester tester, String label) async {
    await tester.tap(labelled(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> tapChip(WidgetTester tester, String label) async {
    final chip = find.widgetWithText(SellerChoiceChip, label).last;
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  Finder list() => find
      .descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      )
      .first;

  void addSampleListings() {
    backend
      ..addListing('Sticky Rice', status: 'paused', category: 'rice')
      ..addListing('Green Mango', status: 'draft', price: null, stock: null)
      ..addListing('Red Chili', category: 'vegetables', price: 3.2, stock: 0)
      ..addListing(
        'Fresh Bok Choy',
        category: 'vegetables',
        price: 1.1,
        stock: 8,
      )
      ..addListing('Keo Romeat Mango', photo: true);
  }

  testWidgets('lists the farm products with their state and stock', (
    tester,
  ) async {
    addSampleListings();
    await openProducts(tester);

    expect(find.text('My products'), findsOneWidget);
    expect(find.text('5 products'), findsOneWidget);
    expect(find.text('Keo Romeat Mango'), findsOneWidget);
    expect(find.text('\$2.50 / kg'), findsWidgets);
    expect(find.text('120 kg in stock'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Sticky Rice'),
      300,
      scrollable: list(),
    );
    await tester.pumpAndSettle();
    expect(find.text('8 kg left'), findsOneWidget);
    expect(find.text('No stock left'), findsOneWidget);
    expect(
      find.descendant(
        of: card('Red Chili'),
        matching: find.text('Out of stock'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card('Green Mango'), matching: find.text('Draft')),
      findsOneWidget,
    );
    expect(find.text('No price yet'), findsOneWidget);
    expect(
      find.descendant(of: card('Sticky Rice'), matching: find.text('Paused')),
      findsOneWidget,
    );
  });

  testWidgets('status chips and search narrow the list', (tester) async {
    addSampleListings();
    await openProducts(tester);

    await tapChip(tester, 'Draft');
    expect(find.text('1 product'), findsOneWidget);
    expect(find.text('Green Mango'), findsOneWidget);
    expect(find.text('Keo Romeat Mango'), findsNothing);

    await tapChip(tester, 'All');
    await tester.enterText(find.byType(TextField), 'mango');
    await tester.pumpAndSettle();
    expect(find.text('2 products'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'durian');
    await tester.pumpAndSettle();
    expect(find.text('No matching products'), findsOneWidget);
  });

  testWidgets('the filter sheet filters by category and sorts by price', (
    tester,
  ) async {
    addSampleListings();
    await openProducts(tester);

    await tester.tap(labelled('Filter products'));
    await tester.pumpAndSettle();
    expect(find.text('Filter products'), findsWidgets);
    await tapChip(tester, 'Vegetables');
    await tapChip(tester, 'Price');
    await tapText(tester, 'Show products');

    expect(find.text('2 products'), findsOneWidget);
    final bokChoy = tester.getTopLeft(find.text('Fresh Bok Choy')).dy;
    final chili = tester.getTopLeft(find.text('Red Chili')).dy;
    expect(bokChoy, lessThan(chili), reason: r'$1.10 before $3.20');
  });

  testWidgets('update stock sends the new quantity', (tester) async {
    backend.addListing('Red Chili', category: 'vegetables', stock: 0);
    await openProducts(tester);

    await openActions(tester, 'Red Chili');
    expect(find.text('No stock left'), findsWidgets);
    await tapAction(tester, 'Update stock');
    await tester.enterText(find.byType(TextField).last, '40');
    await tapText(tester, 'Save');

    expect(backend.productUpdates.single, {'stock_quantity': 40});
    expect(find.text('Red Chili: 40 kg in stock.'), findsOneWidget);
    expect(find.text('40 kg in stock'), findsOneWidget);
    expect(find.text('Active'), findsWidgets);
  });

  testWidgets('change price checks the amount, then saves it', (tester) async {
    backend.addListing('Keo Romeat Mango');
    await openProducts(tester);

    await openActions(tester, 'Keo Romeat Mango');
    await tapAction(tester, 'Change price');
    await tester.enterText(find.byType(TextField).last, '0');
    await tapText(tester, 'Save');
    expect(find.text('Enter an amount above 0.'), findsOneWidget);
    expect(backend.productUpdates, isEmpty);

    await tester.enterText(find.byType(TextField).last, '3.75');
    await tapText(tester, 'Save');
    expect(backend.productUpdates.single, {'price': 3.75});
    expect(find.text('\$3.75 / kg'), findsOneWidget);
  });

  testWidgets('pause and resume a listing', (tester) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openProducts(tester);

    await openActions(tester, 'Keo Romeat Mango');
    await tapAction(tester, 'Pause listing');
    expect(backend.productUpdates.last, {'status': 'paused'});
    expect(find.text('Paused'), findsWidgets);

    await openActions(tester, 'Keo Romeat Mango');
    await tapAction(tester, 'Resume listing');
    expect(backend.productUpdates.last, {'status': 'published'});
    expect(find.text('Keo Romeat Mango is now for sale.'), findsOneWidget);
  });

  testWidgets('an incomplete draft cannot be published', (tester) async {
    backend.addListing('Green Mango', status: 'draft', price: null);
    await openProducts(tester);

    await openActions(tester, 'Green Mango');
    await tapAction(tester, 'Publish listing');
    expect(
      find.text(
        'Add a category, a price, stock and a photo before publishing.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('delete asks first, then removes the product', (tester) async {
    backend
      ..addListing('Sticky Rice')
      ..addListing('Red Chili');
    await openProducts(tester);

    await openActions(tester, 'Red Chili');
    await tapAction(tester, 'Delete product');
    expect(find.text('Delete Red Chili?'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(backend.listings, hasLength(2));

    await openActions(tester, 'Red Chili');
    await tapAction(tester, 'Delete product');
    await tapText(tester, 'Delete');
    expect(backend.listings, hasLength(1));
    expect(find.text('Red Chili was deleted.'), findsOneWidget);
    expect(find.text('1 product'), findsOneWidget);
  });

  testWidgets('view details opens the saved listing', (tester) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openProducts(tester);

    await openActions(tester, 'Keo Romeat Mango');
    await tapAction(tester, 'View product details');
    expect(find.byType(ProductPreviewScreen), findsOneWidget);
    expect(find.text('Sweet and fresh.'), findsOneWidget);
    expect(find.text('Edit product'), findsNothing);
  });

  testWidgets('empty farm offers to add a product', (tester) async {
    await openProducts(tester);

    expect(find.text('No products yet'), findsOneWidget);
    await tester.tap(labelled('Add product').first);
    await tester.pumpAndSettle();
    expect(find.byType(UploadProductScreen), findsOneWidget);
  });

  testWidgets('a failed refresh keeps the list', (tester) async {
    backend.addListing('Keo Romeat Mango');
    await openProducts(tester);
    backend.offline = true;
    await tester.drag(find.text('Keo Romeat Mango'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('Keo Romeat Mango'), findsOneWidget);
    backend.offline = false;
  });

  testWidgets('fits a small phone', (tester) async {
    addSampleListings();
    await openProducts(tester);
    usePhone(tester, smallPhone);
    await tester.pumpAndSettle();
    await openActions(tester, 'Keo Romeat Mango');
    expect(tester.takeException(), isNull);
  });
}
