import 'package:farmyerng/screens/farmer/edit_product_screen.dart';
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

  /// Opens "Edit product" from the pencil on [name]'s card.
  Future<void> openEdit(WidgetTester tester, String name) async {
    await openFarmerHome(tester, backend);
    await tapText(tester, 'My Products');
    final pencil = find.descendant(
      of: find.ancestor(
        of: find.text(name),
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.padding == const EdgeInsets.all(12),
        ),
      ),
      matching: labelled('Edit'),
    );
    await tester.tap(pencil);
    await tester.pumpAndSettle();
    expect(find.byType(EditProductScreen), findsOneWidget);
  }

  /// The text input under the field labelled [label].
  Finder input(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(SellerTextField),
    ),
    matching: find.byType(TextField),
  );

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.ensureVisible(input(label));
    await tester.pumpAndSettle();
    await tester.enterText(input(label), text);
    await tester.pumpAndSettle();
  }

  Future<void> tapLabelled(WidgetTester tester, String label) async {
    final target = labelled(label).first;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) => tapText(tester, 'Save changes');

  testWidgets('opens filled in from the listing', (tester) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openEdit(tester, 'Keo Romeat Mango');

    expect(find.text('Edit product'), findsOneWidget);
    expect(find.text('Keo Romeat Mango'), findsOneWidget);
    expect(find.text('Fruits'), findsOneWidget);
    expect(find.text('Sweet and fresh.'), findsOneWidget);
    expect(find.text('2.50'), findsOneWidget);
    expect(find.text('Per kg'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('Stock (kg)'), findsOneWidget);
    expect(find.text('Main'), findsOneWidget);
  });

  testWidgets('saving sends the form and updates the list', (tester) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openEdit(tester, 'Keo Romeat Mango');

    await type(tester, 'Product name *', 'Keo Romeat Mango XL');
    await type(tester, 'Selling price *', '3.75');
    final organicYes = find.widgetWithText(SellerChoiceChip, 'Yes').first;
    await tester.ensureVisible(organicYes);
    await tester.pumpAndSettle();
    await tester.tap(organicYes);
    await tester.pumpAndSettle();
    await save(tester);

    final sent = backend.lastEdit!;
    expect(sent['name'], 'Keo Romeat Mango XL');
    expect(sent['price'], '3.75');
    expect(sent['unit'], 'kg');
    expect(sent['stock_quantity'], '120');
    expect(sent['category'], 'fruits');
    expect(sent['is_organic'], '1');
    expect(sent.keys.where((k) => k.startsWith('remove_photos')), isEmpty);
    expect(find.byType(EditProductScreen), findsNothing);
    expect(find.text('Keo Romeat Mango XL is updated.'), findsOneWidget);
    expect(find.text('\$3.75 / kg'), findsOneWidget);
  });

  testWidgets('photos can be removed and added', (tester) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openEdit(tester, 'Keo Romeat Mango');

    await tapLabelled(tester, 'Remove photo');
    expect(find.text('Main'), findsNothing);
    await tapText(tester, 'Add photos');
    await tapText(tester, 'Gallery');
    expect(find.text('Main'), findsOneWidget);
    await save(tester);

    expect(backend.lastEdit!['remove_photos[0]'], '1');
    expect(backend.lastEditPhotos, 1);
  });

  testWidgets('a listing for sale keeps its name, price and a photo', (
    tester,
  ) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openEdit(tester, 'Keo Romeat Mango');

    await type(tester, 'Product name *', '');
    await type(tester, 'Selling price *', '');
    await tapLabelled(tester, 'Remove photo');
    await save(tester);

    expect(backend.lastEdit, isNull);
    expect(find.text('Enter a product name.'), findsOneWidget);
    expect(find.text('Enter a selling price.'), findsOneWidget);
    expect(find.text('Add at least 1 photo of your product.'), findsOneWidget);
  });

  testWidgets('a draft can be saved without a price or photo', (tester) async {
    backend.addListing('Green Mango', status: 'draft', price: null);
    await openEdit(tester, 'Green Mango');

    expect(find.text('Selling price'), findsOneWidget);
    await save(tester);
    expect(backend.lastEdit!['price'], '');
    expect(find.text('Green Mango is updated.'), findsOneWidget);
  });

  testWidgets('a failed save keeps the form open', (tester) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openEdit(tester, 'Keo Romeat Mango');

    await type(tester, 'Selling price *', '4');
    backend.offline = true;
    await save(tester);
    expect(
      find.text('Could not reach the server. Check your internet connection.'),
      findsOneWidget,
    );
    expect(find.byType(EditProductScreen), findsOneWidget);
    expect(find.text('4'), findsOneWidget, reason: 'The changes stay');
    backend.offline = false;
  });

  testWidgets('the stock buttons change the quantity', (tester) async {
    backend.addListing('Keo Romeat Mango', stock: 2, photo: true);
    await openEdit(tester, 'Keo Romeat Mango');

    String stock() => tester
        .widget<TextField>(
          find.byWidgetPredicate(
            (w) => w is TextField && w.textAlign == TextAlign.center,
          ),
        )
        .controller!
        .text;

    await tapLabelled(tester, 'More stock');
    expect(stock(), '3');
    for (var i = 0; i < 5; i++) {
      await tapLabelled(tester, 'Less stock');
    }
    expect(stock(), '0', reason: 'Never below 0');
    await save(tester);
    expect(backend.lastEdit!['stock_quantity'], '0');
  });

  testWidgets('leaving with changes asks first', (tester) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openEdit(tester, 'Keo Romeat Mango');

    await tapText(tester, 'Cancel');
    expect(find.byType(EditProductScreen), findsNothing, reason: 'No changes');

    await tester.tap(labelled('Edit').first);
    await tester.pumpAndSettle();
    await type(tester, 'Product name *', 'Something else');
    await tapLabelled(tester, 'Back');
    expect(find.text('Discard changes?'), findsOneWidget);
    await tapText(tester, 'Keep editing');
    expect(find.byType(EditProductScreen), findsOneWidget);

    await tapLabelled(tester, 'Back');
    await tapText(tester, 'Discard');
    expect(find.byType(EditProductScreen), findsNothing);
    expect(backend.lastEdit, isNull);
  });

  testWidgets('delete product asks, then removes it', (tester) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openEdit(tester, 'Keo Romeat Mango');

    await tapText(tester, 'Delete product');
    expect(find.text('Delete Keo Romeat Mango?'), findsOneWidget);
    await tapText(tester, 'Delete');

    expect(backend.listings, isEmpty);
    expect(find.byType(EditProductScreen), findsNothing);
    expect(find.text('Keo Romeat Mango was deleted.'), findsOneWidget);
  });

  testWidgets('fits a small phone', (tester) async {
    backend.addListing('Keo Romeat Mango', photo: true);
    await openEdit(tester, 'Keo Romeat Mango');
    usePhone(tester, smallPhone);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete product'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
