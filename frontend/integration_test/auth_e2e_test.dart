// End-to-end checks on a device against the real Laravel backend.
//
//   flutter test integration_test -d emulator-5554 \
//     --dart-define=QA_EMAIL=... --dart-define=QA_PASSWORD=...
//
// QA_EMAIL must be a verified account with QA_PASSWORD (a test account).
import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/widgets/auth/auth_flow.dart';
import 'package:farmyerng/screens/auth/register_screen.dart';
import 'package:farmyerng/screens/auth/sign_in_screen.dart';
import 'package:farmyerng/screens/choose_account_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const qaEmail = String.fromEnvironment('QA_EMAIL');
const qaPassword = String.fromEnvironment('QA_PASSWORD');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Finder field(int i) => find.byType(TextField).at(i);

  /// Types into a field through its controller (works in profile builds,
  /// where the test keyboard is not connected).
  Future<void> type(WidgetTester tester, Finder f, String text) async {
    final controller = tester.widget<TextField>(f).controller!;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    await tester.pump();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final f = find.text(text).last;
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  /// Waits for slow network calls (the database is remote).
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 120 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.pumpAndSettle();
    if (finder.evaluate().isEmpty) {
      final texts = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .whereType<String>()
          .join(' | ');
      // ignore: avoid_print
      print('On screen instead: $texts');
    }
    expect(finder, findsWidgets);
  }

  setUp(() async => AuthSession.instance.signOut());

  testWidgets('launch → choose account → wrong password is refused', (
    tester,
  ) async {
    await tester.pumpWidget(const FarmYerngApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'Get Started');
    for (var i = 0; i < 2; i++) {
      await tapText(tester, 'Next');
    }
    await tapText(tester, 'Get Started');
    expect(find.byType(ChooseAccountTypeScreen), findsOneWidget);

    await tapText(tester, 'Continue as Customer');
    await type(tester, field(0), qaEmail);
    await type(tester, field(1), 'Wrong-${qaPassword}9');
    await tapText(tester, 'Sign In');
    await waitFor(tester, find.text('Incorrect email or password.'));
  });

  testWidgets('sign in with Remember Me → home → session restored → log out', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SignInScreen()));
    await tester.pumpAndSettle();
    await type(tester, field(0), qaEmail);
    await type(tester, field(1), qaPassword);
    await tester.tap(find.text('Remember Me'));
    await tapText(tester, 'Sign In');

    await waitFor(tester, find.byType(AppTabs));
    final user = AuthSession.instance.user!;
    expect(user.email, qaEmail);
    expect(
      find.textContaining('Hello, ${user.name.split(' ').first}'),
      findsOneWidget,
    );

    // Like a relaunch: forget the in-memory session, restore from storage.
    final token = AuthSession.instance.token;
    expect(await AuthSession.instance.store.read(), token);
    expect(await restoreSession(), isTrue);
    expect(AuthSession.instance.user!.email, qaEmail);

    await tapText(tester, 'Account');
    expect(find.text(qaEmail), findsOneWidget);
    await tapText(tester, 'Log Out');
    await tapText(tester, 'Log Out');
    await waitFor(tester, find.byType(ChooseAccountTypeScreen));
    expect(await AuthSession.instance.store.read(), isNull);
    expect(await restoreSession(), isFalse);
  });

  testWidgets('register sends a real code and opens the code screen', (
    tester,
  ) async {
    final email = 'qa.app.${DateTime.now().millisecondsSinceEpoch}@example.com';
    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
    await tester.pumpAndSettle();
    await type(tester, field(0), 'QA App Tester');
    await type(tester, field(1), email);
    await type(tester, field(2), 'Fresh2026!');
    await type(tester, field(3), 'Fresh2026!');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel(RegExp('I agree to the Terms')));
    await tapText(tester, 'Create Account');

    await waitFor(tester, find.text('Verify Your Email'));
    expect(find.textContaining('Resend in'), findsOneWidget);
    expect(find.textContaining('Code expires in'), findsOneWidget);

    // A wrong code is checked by the server.
    await type(tester, find.byType(TextField), '000001');
    await waitFor(tester, find.textContaining('attempts left'));
  });

  testWidgets('forgot password sends a reset code', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignInScreen()));
    await tester.pumpAndSettle();
    await tapText(tester, 'Forgot Password?');
    await type(tester, field(0), qaEmail);
    await tapText(tester, 'Send Verification Code');
    await waitFor(tester, find.text('Enter Verification Code'));
  });
}
