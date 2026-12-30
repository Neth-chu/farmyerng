import 'package:farmyerng/data/auth_api.dart';
import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/screens/choose_account_screen.dart';
import 'package:farmyerng/screens/farmer/farmer_home_screen.dart';
import 'package:farmyerng/theme/brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_backend.dart';
import 'support/test_setup.dart';

void main() {
  late FakeAuthBackend backend;
  const phone = '+85512345678';

  setUp(() {
    backend = setUpAuth();
    backend.addPhoneUser(phone, 'Fresh2026!');
  });
  tearDown(resetSession);

  Future<void> openDashboard(WidgetTester tester) =>
      openFarmerHome(tester, backend);

  testWidgets('shows the farm and its product counts', (tester) async {
    backend
      ..farmProducts = 24
      ..farmActiveProducts = 18;
    await openDashboard(tester);

    expect(find.text('Sokha Chea'), findsOneWidget);
    expect(find.text('Sokha Farm'), findsOneWidget);
    expect(find.text('24'), findsOneWidget);
    expect(find.text('18 active'), findsOneWidget);
    expect(find.text('Sokha Farm, 18 for sale'), findsOneWidget);
    expect(find.text('No orders yet'), findsOneWidget);
    expect(find.text('No sales yet'), findsOneWidget);
    expect(find.text('Not tracked yet'), findsOneWidget);
  });

  testWidgets('the sales period chips switch the chart', (tester) async {
    await openDashboard(tester);

    await tester.scrollUntilVisible(find.text('Revenue, last 7 days'), 300);
    await tester.pumpAndSettle();
    expect(find.text('Revenue, last 7 days'), findsOneWidget);
    expect(find.text('Fri'), findsOneWidget);

    await tapText(tester, 'Monthly');
    expect(find.text('Revenue, last 6 months'), findsOneWidget);
    expect(find.text('Dec'), findsOneWidget);

    await tapText(tester, 'Daily');
    expect(find.text('Revenue, today'), findsOneWidget);
    expect(find.text('12am'), findsOneWidget);
  });

  testWidgets('screens not built yet say they are coming soon', (tester) async {
    await openDashboard(tester);

    await tapText(tester, 'Orders');
    expect(find.text('Orders is coming soon.'), findsOneWidget);

    await tapText(tester, 'Sales report');
    expect(find.text('Sales report is coming soon.'), findsOneWidget);
  });

  testWidgets('the profile tab logs out', (tester) async {
    await openDashboard(tester);

    await tapText(tester, 'Profile');
    expect(find.text(phone), findsOneWidget);

    await tapText(tester, 'Log Out');
    expect(find.byType(ChooseAccountTypeScreen), findsOneWidget);
    expect(AuthSession.instance.isSignedIn, isFalse);
  });

  testWidgets('fits a small phone', (tester) async {
    await openDashboard(tester);
    usePhone(tester, smallPhone);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sales overview'), 300);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed load can be retried', (tester) async {
    await openFarmerHome(tester, backend, offline: true);

    expect(find.text('Could not load your dashboard'), findsOneWidget);

    backend.offline = false;
    await tapText(tester, 'Try again');
    expect(find.text('Upload new product'), findsOneWidget);
  });
}

/// Signs the farmer in through the fake API, then opens their home. With
/// [offline] the dashboard request fails.
Future<void> openFarmerHome(
  WidgetTester tester,
  FakeAuthBackend backend, {
  bool offline = false,
}) async {
  usePhone(tester);
  final result = await tester.runAsync(
    () => AuthApi.instance.farmerLogin(
      phone: '+85512345678',
      password: 'Fresh2026!',
    ),
  );
  backend.offline = offline;
  await AuthSession.instance.signIn(token: result!.token, user: result.user);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const FarmerHomeScreen(),
    ),
  );
  await tester.pumpAndSettle();
}
