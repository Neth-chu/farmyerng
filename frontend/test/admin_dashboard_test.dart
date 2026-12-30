import 'package:farmyerng/main_admin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> open(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const AdminPreviewApp());
    await tester.pumpAndSettle();
  }

  testWidgets('desktop chart switches period and orders can be searched', (
    tester,
  ) async {
    await open(tester, const Size(1440, 1000));
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('July–December 2026 · USD'), findsOneWidget);
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sophea');
    await tester.pumpAndSettle();
    expect(find.text('FY-1048'), findsOneWidget);
    expect(find.text('FY-1047'), findsNothing);
    await tester.tap(find.text('FY-1048'));
    await tester.pumpAndSettle();
    expect(find.text('Order FY-1048'), findsOneWidget);
    expect(find.text('Fresh tomatoes · 3 kg'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small phone supports review, filtering and empty results', (
    tester,
  ) async {
    await open(tester, const Size(320, 740));
    await tester.scrollUntilVisible(
      find.text('Review order'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Review order'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 5 sample orders'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'unknown');
    await tester.pumpAndSettle();
    expect(find.text('No orders match your search.'), findsOneWidget);
    await tester.tap(find.text('Farmers'));
    await tester.pumpAndSettle();
    expect(find.text('Sokha Organic Farm'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet layout tolerates larger text', (tester) async {
    await open(tester, const Size(800, 1000));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Recent orders'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
