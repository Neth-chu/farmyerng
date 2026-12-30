import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/auth/register_screen.dart';
import 'package:farmyerng/screens/auth/sign_in_screen.dart';
import 'package:farmyerng/widgets/auth/auth_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_setup.dart';

void main() {
  setUp(() async {
    setUpAuth();
    await resetSession();
  });

  for (final (name, size) in [('large', largePhone), ('small', smallPhone)]) {
    testWidgets('splash → intro → choose account → sign in ($name phone)', (
      tester,
    ) async {
      usePhone(tester, size);
      await tester.pumpWidget(const FarmYerngApp());
      // Loading indicator while the saved session is checked.
      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      await tester.pumpAndSettle();

      expect(find.text('Fresh On-Demand Ecosystem'), findsOneWidget);
      await tapText(tester, 'Get Started');

      expect(find.text('Shop the harvest'), findsOneWidget);
      await tapText(tester, 'Next');
      expect(find.text('Meet your growers'), findsOneWidget);
      await tapText(tester, 'Next');
      expect(find.text('Fresh to your door'), findsOneWidget);
      await tapText(tester, 'Get Started');

      expect(find.text('Choose account type'), findsOneWidget);
      expect(find.text('Continue as Farmer'), findsOneWidget);
      expect(find.text('Browse without an account'), findsOneWidget);
      await tapText(tester, 'Continue as Customer');
      expect(find.text('Welcome Back!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('register screen fits and validates ($name phone)', (
      tester,
    ) async {
      usePhone(tester, size);
      await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));

      await tester.enterText(field(0), 'D');
      await tester.enterText(field(1), 'not-an-email');
      await tester.enterText(field(2), 'weak');
      await tester.enterText(field(3), 'different');
      await tester.pump();
      await tapText(tester, 'Create Account');

      expect(find.text('Enter your full name.'), findsOneWidget);
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(
        find.text('Password doesn’t meet the requirements.'),
        findsOneWidget,
      );
      expect(find.text('Passwords don’t match.'), findsOneWidget);
      expect(find.text('Please accept the terms to continue.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('sign in validates empty fields', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(const MaterialApp(home: SignInScreen()));

    await tester.tap(find.text('Sign In'));
    await tester.pump();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  test('password rules match the design', () {
    expect(PasswordRules.isValid('Fresh2026'), isTrue);
    expect(PasswordRules.isValid('fresh2026'), isFalse);
    expect(PasswordRules.isValid('FRESH2026'), isFalse);
    expect(PasswordRules.isValid('FreshFarm'), isFalse);
    expect(PasswordRules.isValid('Fr2026'), isFalse);
    expect(PasswordRules.score(''), 0);
    expect(PasswordRules.score('Fresh2026!'), 4);
  });

  test('email check', () {
    expect(EmailField.isValid('dara@gmail.com'), isTrue);
    expect(EmailField.isValid(' dara@gmail.com '), isTrue);
    expect(EmailField.isValid('dara@gmail'), isFalse);
    expect(EmailField.isValid('dara.gmail.com'), isFalse);
  });
}
