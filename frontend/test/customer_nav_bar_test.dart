import 'package:farmyerng/widgets/customer_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('highlight moves continuously and follows rapid tab changes', (
    tester,
  ) async {
    var selected = CustomerTab.home;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: CustomerNavBar(
              selected: selected,
              onSelect: (tab) => setState(() => selected = tab),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final indicator = find.byType(FractionallySizedBox);
    final start = tester.getCenter(indicator).dx;
    await tester.tap(find.text('Profile'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final midway = tester.getCenter(indicator).dx;
    expect(midway, greaterThan(start));
    expect(midway, lessThan(tester.getCenter(find.text('Profile')).dx));
    await tester.tap(find.text('Cart'));
    await tester.pump();
    expect(tester.getCenter(indicator).dx, closeTo(midway, 0.01));
    await tester.pumpAndSettle();
    expect(selected, CustomerTab.cart);
    expect(
      tester.getCenter(indicator).dx,
      closeTo(tester.getCenter(find.text('Cart')).dx, 0.01),
    );
    expect(tester.takeException(), isNull);
  });
}
