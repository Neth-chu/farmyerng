import 'package:farmyerng/screens/farmer/product_preview_screen.dart';
import 'package:farmyerng/screens/farmer/upload_product_screen.dart';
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

  Future<void> openForm(WidgetTester tester) async {
    await openFarmerHome(tester, backend);
    await tapText(tester, 'Upload new product');
    expect(find.byType(UploadProductScreen), findsOneWidget);
  }

  Finder field(String label) => find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(TextField),
  );

  /// Scrolls the form until [text] is built and on screen.
  Future<void> reveal(WidgetTester tester, String text) async {
    final finder = find.text(text);
    final list = find
        .descendant(
          of: find.byType(UploadProductScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
      await tester.drag(list, const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(finder.last);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await reveal(tester, text);
    await tapText(tester, text);
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    await reveal(tester, label);
    await tester.enterText(field(label), text);
    await tester.pumpAndSettle();
  }

  Future<void> fillRequired(WidgetTester tester) async {
    await type(tester, 'Product name *', 'Fresh Mango');
    await reveal(tester, 'Category *');
    await tester.tap(find.bySemanticsLabel(RegExp('^Category')));
    await tester.pumpAndSettle();
    await tapText(tester, '🥭 Fruits');
    await tap(tester, 'Gallery');
    await type(tester, 'Selling price *', '2.5');
    await type(tester, 'Available quantity *', '120');
  }

  testWidgets('a farmer publishes a product and the dashboard updates', (
    tester,
  ) async {
    await openForm(tester);
    expect(find.text('Upload your product'), findsOneWidget);
    expect(find.text('Sokha Farm'), findsOneWidget); // farm name, read-only

    await fillRequired(tester);
    expect(find.text('Main'), findsOneWidget);
    expect(find.text(r'$2.50 / kg'), findsOneWidget);

    await tap(tester, 'Limited stock');
    await tap(tester, 'Publish product');

    expect(find.byType(UploadProductScreen), findsNothing);
    expect(find.text('Fresh Mango is now for sale.'), findsOneWidget);
    final sent = backend.lastProduct!;
    expect(sent['status'], 'published');
    expect(sent['name'], 'Fresh Mango');
    expect(sent['category'], 'fruits');
    expect(sent['price'], '2.5');
    expect(sent['unit'], 'kg');
    expect(sent['stock_quantity'], '120');
    expect(sent['availability'], 'limited');
    expect(sent['contact_phone'], '+85512345678');
    expect(sent.containsKey('chemical_free'), isFalse); // not specified
    expect(backend.lastProductPhotos, 1);
    expect(find.text('1 active'), findsOneWidget); // dashboard reloaded
  });

  testWidgets('required fields are checked before sending', (tester) async {
    await openForm(tester);

    await tap(tester, 'Publish product');

    expect(backend.lastProduct, isNull);
    expect(find.byType(UploadProductScreen), findsOneWidget);
    expect(find.text('Enter a product name.'), findsOneWidget);
    expect(find.text('Choose a category.'), findsOneWidget);
    expect(find.text('Add at least 1 photo of your product.'), findsOneWidget);
    expect(find.text('Enter a selling price.'), findsOneWidget);
    expect(find.text('Enter the available quantity.'), findsOneWidget);
  });

  testWidgets('a draft needs only a name', (tester) async {
    await openForm(tester);
    await type(tester, 'Product name *', 'Rice');

    await tap(tester, 'Save as draft');
    expect(find.text('Rice is saved as a draft.'), findsOneWidget);
    expect(backend.lastProduct!['status'], 'draft');
    expect(backend.lastProductPhotos, 0);
  });

  testWidgets('server errors show under the field', (tester) async {
    await openForm(tester);
    await fillRequired(tester);
    await type(tester, 'Selling price *', '5000');

    await tap(tester, 'Publish product');

    expect(find.byType(UploadProductScreen), findsOneWidget);
    expect(
      find.text('The price must not be greater than 1000.'),
      findsOneWidget,
    );
  });

  final removeButtons = find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.label == 'Remove photo',
  );

  testWidgets('photos can be removed', (tester) async {
    await openForm(tester);
    await tap(tester, 'Gallery');
    await tap(tester, 'Gallery');
    expect(removeButtons, findsNWidgets(2));
    expect(find.text('Main'), findsOneWidget);

    await tester.tap(removeButtons.first);
    await tester.pumpAndSettle();
    expect(removeButtons, findsOneWidget);
    expect(find.text('Main'), findsOneWidget); // the next photo is main
  });

  testWidgets('at most six photos are kept', (tester) async {
    await openForm(tester);
    for (var i = 0; i < 6; i++) {
      await tap(tester, 'Gallery');
    }
    expect(find.text('You can add up to 6 photos.'), findsNothing);
    await tap(tester, 'Gallery');
    expect(find.text('You can add up to 6 photos.'), findsOneWidget);
  });

  testWidgets('turning delivery off hides its fields', (tester) async {
    await openForm(tester);
    await reveal(tester, 'Delivery fee');
    expect(find.text('Delivery fee'), findsOneWidget);
    // "No" chips: organic, chemical-free, farm pickup, delivery.
    await tester.ensureVisible(find.text('No').at(3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No').at(3));
    await tester.pumpAndSettle();
    expect(find.text('Delivery fee'), findsNothing);
  });

  testWidgets('the back button returns to the dashboard', (tester) async {
    await openForm(tester);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(UploadProductScreen), findsNothing);
    expect(find.text('Upload new product'), findsOneWidget);
  });

  group('preview', () {
    Future<void> openPreview(WidgetTester tester) async {
      await tap(tester, 'Preview product listing');
      expect(find.byType(ProductPreviewScreen), findsOneWidget);
    }

    testWidgets('shows the listing and publishes on confirm', (tester) async {
      await openForm(tester);
      await fillRequired(tester);
      await type(tester, 'Variety', 'Keo Romeat Mango');
      await type(tester, 'Minimum order', '5');

      await openPreview(tester);
      expect(find.text('Product preview'), findsOneWidget);
      expect(find.text('Fresh Mango'), findsOneWidget);
      expect(find.text('Keo Romeat Mango'), findsOneWidget);
      expect(find.text('Fruits'), findsOneWidget);
      expect(find.text('Available'), findsWidgets);
      expect(find.text(r'$2.50'), findsOneWidget);
      expect(find.text('120 kg'), findsOneWidget);
      expect(find.text('5 kg'), findsOneWidget);
      expect(find.text('Sokha Chea'), findsOneWidget);
      expect(backend.lastProduct, isNull);

      await tapText(tester, 'Confirm and publish');

      expect(find.byType(ProductPreviewScreen), findsNothing);
      expect(find.byType(UploadProductScreen), findsNothing);
      expect(find.text('Fresh Mango is now for sale.'), findsOneWidget);
      expect(backend.lastProduct!['status'], 'published');
    });

    testWidgets('edit product goes back without sending', (tester) async {
      await openForm(tester);
      await type(tester, 'Product name *', 'Rice');
      await openPreview(tester);

      await tapText(tester, 'Edit product');

      expect(find.byType(ProductPreviewScreen), findsNothing);
      expect(find.byType(UploadProductScreen), findsOneWidget);
      expect(backend.lastProduct, isNull);
    });

    testWidgets('confirming an incomplete listing shows the form errors', (
      tester,
    ) async {
      await openForm(tester);
      await type(tester, 'Product name *', 'Rice');
      await openPreview(tester);
      expect(find.text('No price yet'), findsOneWidget);

      await tapText(tester, 'Confirm and publish');

      expect(find.byType(UploadProductScreen), findsOneWidget);
      expect(find.text('Choose a category.'), findsOneWidget);
      expect(backend.lastProduct, isNull);
    });
  });

  testWidgets('fits a small phone', (tester) async {
    await openForm(tester);
    usePhone(tester, smallPhone);
    await tester.pumpAndSettle();
    await tap(tester, 'Publish product');
    expect(tester.takeException(), isNull);
  });
}
