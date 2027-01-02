import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/auth/farmer_register_screen.dart';
import 'package:farmyerng/screens/auth/farmer_sign_in_screen.dart';
import 'package:farmyerng/screens/auth/otp_screen.dart';
import 'package:farmyerng/screens/auth/register_screen.dart';
import 'package:farmyerng/screens/auth/sign_in_screen.dart';
import 'package:farmyerng/screens/choose_account_screen.dart';
import 'package:farmyerng/screens/farmer/farmer_home_screen.dart';
import 'package:farmyerng/screens/splash_screen.dart';
import 'package:farmyerng/widgets/auth/auth_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_backend.dart';
import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi;

void main() {
  late FakeAuthBackend backend;
  late FakeGoogle google;

  setUp(() async {
    google = FakeGoogle();
    backend = setUpAuth(google: google);
    await resetSession();
  });

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    usePhone(tester);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pumpAndSettle();
  }

  Future<void> enterCode(WidgetTester tester, String code) async {
    await tester.enterText(find.byType(TextField), code);
    await tester.pumpAndSettle();
  }

  bool onShop() => find.byType(AppTabs).evaluate().isNotEmpty;

  group('registration', () {
    Future<void> fillRegister(
      WidgetTester tester, {
      String email = 'dara@gmail.com',
    }) async {
      await tester.enterText(field(0), 'Dara Sok');
      await tester.enterText(field(1), email);
      await tester.enterText(field(2), 'Fresh2026!');
      await tester.enterText(field(3), 'Fresh2026!');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel(RegExp('I agree to the Terms')));
      await tapText(tester, 'Create Account');
    }

    testWidgets('valid Gmail → email code → signed in', (tester) async {
      await pumpScreen(tester, const RegisterScreen());
      await fillRegister(tester, email: 'Dara@Gmail.com');

      expect(find.text('Verify Your Email'), findsOneWidget);
      expect(find.text('d***@gmail.com'), findsOneWidget);
      expect(find.text('Resend in 01:00'), findsOneWidget);
      expect(find.text('Code expires in 05:00'), findsOneWidget);

      await enterCode(tester, backend.lastCode('dara@gmail.com')!);

      expect(onShop(), isTrue);
      expect(find.text('Welcome back, Dara Sok!'), findsOneWidget);
      expect(AuthSession.instance.user!.email, 'dara@gmail.com');
      expect(await AuthSession.instance.store.read(), isNotNull);
    });

    testWidgets('without codes, sign-up opens the shop', (tester) async {
      backend.codesRequired = false;
      await pumpScreen(tester, const RegisterScreen());
      await fillRegister(tester);

      expect(find.text('Verify Your Email'), findsNothing);
      expect(onShop(), isTrue);
      expect(find.text('Welcome to FarmYerng, Dara Sok!'), findsOneWidget);
      expect(await AuthSession.instance.store.read(), isNotNull);
    });

    testWidgets('existing email shows the server message', (tester) async {
      backend.addUser('dara@gmail.com', 'Fresh2026!');
      await pumpScreen(tester, const RegisterScreen());
      await fillRegister(tester);

      expect(
        find.text(
          'An account with this email already exists. Sign in instead.',
        ),
        findsOneWidget,
      );
      expect(find.text('Verify Your Email'), findsNothing);
    });
  });

  group('email code', () {
    Future<void> toCodeScreen(WidgetTester tester) async {
      backend.addUser('dara@gmail.com', 'Fresh2026!', verified: false);
      await pumpScreen(tester, const SignInScreen());
      await tester.enterText(field(0), 'dara@gmail.com');
      await tester.enterText(field(1), 'Fresh2026!');
      await tapText(tester, 'Sign In');
    }

    testWidgets('unverified login goes to the code screen', (tester) async {
      await toCodeScreen(tester);

      expect(find.text('Verify Your Email'), findsOneWidget);
      expect(
        find.text(
          'Please verify your email address first. We sent you a code.',
        ),
        findsOneWidget,
      );
      expect(AuthSession.instance.isSignedIn, isFalse);
    });

    testWidgets('wrong code shows attempts left, five lock it', (tester) async {
      await toCodeScreen(tester);
      final code = backend.lastCode('dara@gmail.com')!;
      final wrong = code == '000000' ? '111111' : '000000';

      await enterCode(tester, wrong);
      expect(find.text('Incorrect code. 4 attempts left.'), findsOneWidget);

      for (var i = 0; i < 4; i++) {
        await enterCode(tester, wrong);
      }
      expect(
        find.text('Too many wrong codes. Request a new one.'),
        findsOneWidget,
      );

      // Locked: even the right code can't be submitted.
      await enterCode(tester, code);
      expect(onShop(), isFalse);
    });

    testWidgets('resend after the countdown sends a new code', (tester) async {
      await toCodeScreen(tester);
      final sentBefore = backend.sentCodes.length;

      expect(find.text('Resend code'), findsNothing);
      await tester.pump(const Duration(seconds: 61));
      await tapText(tester, 'Resend code');

      expect(backend.sentCodes.length, sentBefore + 1);
      expect(
        find.text('We sent a new code to d***@gmail.com.'),
        findsOneWidget,
      );
      expect(find.text('Resend in 01:00'), findsOneWidget);

      await enterCode(tester, backend.lastCode('dara@gmail.com')!);
      expect(onShop(), isTrue);
    });

    testWidgets('code expires after five minutes', (tester) async {
      await toCodeScreen(tester);

      await tester.pump(const Duration(minutes: 5, seconds: 1));
      await tester.pump();

      expect(
        find.text('This code has expired. Request a new one.'),
        findsOneWidget,
      );
      expect(find.text('Resend code'), findsOneWidget);
    });
  });

  group('login', () {
    testWidgets('correct password signs in; Remember Me keeps the token', (
      tester,
    ) async {
      backend.addUser('dara@gmail.com', 'Fresh2026!');
      await pumpScreen(tester, const SignInScreen());
      await tester.enterText(field(0), 'dara@gmail.com');
      await tester.enterText(field(1), 'Fresh2026!');
      await tester.tap(find.text('Remember Me'));
      await tapText(tester, 'Sign In');

      expect(onShop(), isTrue);
      expect(AuthSession.instance.user!.name, 'Dara Sok');
      expect(await AuthSession.instance.store.read(), isNotNull);
    });

    testWidgets('without Remember Me the token is not saved', (tester) async {
      backend.addUser('dara@gmail.com', 'Fresh2026!');
      await pumpScreen(tester, const SignInScreen());
      await tester.enterText(field(0), 'dara@gmail.com');
      await tester.enterText(field(1), 'Fresh2026!');
      await tapText(tester, 'Sign In');

      expect(onShop(), isTrue);
      expect(await AuthSession.instance.store.read(), isNull);
    });

    testWidgets('wrong password shows an error', (tester) async {
      backend.addUser('dara@gmail.com', 'Fresh2026!');
      await pumpScreen(tester, const SignInScreen());
      await tester.enterText(field(0), 'dara@gmail.com');
      await tester.enterText(field(1), 'Wrong2026!');
      await tapText(tester, 'Sign In');

      expect(find.text('Incorrect email or password.'), findsOneWidget);
      expect(onShop(), isFalse);
    });

    testWidgets('no connection shows a clear message', (tester) async {
      backend.offline = true;
      await pumpScreen(tester, const SignInScreen());
      await tester.enterText(field(0), 'dara@gmail.com');
      await tester.enterText(field(1), 'Fresh2026!');
      await tapText(tester, 'Sign In');

      expect(
        find.text(
          'Could not reach the server. Check your internet connection.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('saved session opens the shop from the splash', (tester) async {
      backend.addUser('dara@gmail.com', 'Fresh2026!');
      await AuthSession.instance.store.write(
        backend.tokens.keys.firstOrNull ?? _login(backend),
      );

      usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(home: SplashScreen(restore: restoreSession)),
      );
      await tester.pumpAndSettle();

      expect(onShop(), isTrue);
      expect(AuthSession.instance.user!.email, 'dara@gmail.com');
    });

    testWidgets('revoked saved token goes to Get Started', (tester) async {
      await AuthSession.instance.store.write('revoked-token');

      usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(home: SplashScreen(restore: restoreSession)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Get Started'), findsOneWidget);
      expect(await AuthSession.instance.store.read(), isNull);
    });

    testWidgets('log out revokes the token and returns to Welcome', (
      tester,
    ) async {
      backend.addUser('dara@gmail.com', 'Fresh2026!');
      final token = _login(backend);
      await AuthSession.instance.signIn(
        token: token,
        user: const AuthUser(id: 1, name: 'Dara Sok', email: 'dara@gmail.com'),
      );

      usePhone(tester);
      await tester.pumpWidget(MaterialApp(home: AppTabs(api: fakeApi())));
      await tester.pumpAndSettle();
      await tapText(tester, 'Profile');
      expect(find.text('dara@gmail.com'), findsOneWidget);
      expect(find.text('DS'), findsWidgets);

      await tapText(tester, 'Log out');
      await tapText(tester, 'Log out'); // confirm

      expect(find.byType(ChooseAccountTypeScreen), findsOneWidget);
      expect(AuthSession.instance.isSignedIn, isFalse);
      expect(await AuthSession.instance.store.read(), isNull);
      expect(backend.tokens, isNot(contains(token)));
      expect(google.signOuts, 1);
    });
  });

  group('choose account type', () {
    testWidgets('browse without an account opens the shop', (tester) async {
      await pumpScreen(tester, const ChooseAccountTypeScreen());
      await tapText(tester, 'Browse without an account');

      expect(onShop(), isTrue);
      expect(AuthSession.instance.isSignedIn, isFalse);
    });

    testWidgets('Khmer is not built yet', (tester) async {
      await pumpScreen(tester, const ChooseAccountTypeScreen());
      await tester.tap(find.bySemanticsLabel('Switch to Khmer'));
      await tester.pumpAndSettle();
      expect(find.text('Khmer is coming soon.'), findsOneWidget);
    });

    testWidgets('continue as farmer opens the farmer sign-in', (tester) async {
      await pumpScreen(tester, const ChooseAccountTypeScreen());
      await tapText(tester, 'Continue as Farmer');
      expect(find.byType(FarmerSignInScreen), findsOneWidget);
      expect(find.text('Welcome, Farmer!'), findsOneWidget);
    });

    testWidgets('switch account type returns here from sign-in', (
      tester,
    ) async {
      await pumpScreen(tester, const ChooseAccountTypeScreen());
      await tapText(tester, 'Continue as Customer');
      expect(find.byType(SignInScreen), findsOneWidget);

      await tapText(tester, 'Switch account type');
      expect(find.byType(ChooseAccountTypeScreen), findsOneWidget);
      expect(find.byType(SignInScreen), findsNothing);
    });

    testWidgets('fits a small phone', (tester) async {
      usePhone(tester, smallPhone);
      await tester.pumpWidget(
        const MaterialApp(home: ChooseAccountTypeScreen()),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('farmer sign-in', () {
    const phone = '+85512345678';

    Future<void> fillIn(WidgetTester tester, String local, String pass) async {
      await tester.enterText(field(0), local);
      await tester.enterText(field(1), pass);
      await tester.pump();
    }

    testWidgets('phone and password open the farmer home', (tester) async {
      backend.addPhoneUser(phone, 'Fresh2026!');
      await pumpScreen(tester, const FarmerSignInScreen());
      await fillIn(tester, '012 345 678', 'Fresh2026!');
      await tapText(tester, 'Sign In');

      expect(backend.lastFarmerPhone, phone);
      expect(find.byType(FarmerHomeScreen), findsOneWidget);
      expect(find.text('Sokha Chea'), findsOneWidget);
      expect(find.text('Sokha Farm'), findsOneWidget);
      expect(AuthSession.instance.user!.isFarmer, isTrue);

      await tapText(tester, 'Profile');
      await tapText(tester, 'Log Out');
      expect(find.byType(ChooseAccountTypeScreen), findsOneWidget);
      expect(AuthSession.instance.isSignedIn, isFalse);
    });

    testWidgets('a wrong password shows the error banner', (tester) async {
      backend.addPhoneUser(phone, 'Fresh2026!');
      await pumpScreen(tester, const FarmerSignInScreen());
      await fillIn(tester, '12345678', 'Wrong2026!');
      await tapText(tester, 'Sign In');

      expect(
        find.text('Phone number or password is incorrect.'),
        findsOneWidget,
      );
      expect(find.byType(FarmerHomeScreen), findsNothing);

      // Typing again clears it.
      await tester.enterText(field(1), 'Fresh2026');
      await tester.pump();
      expect(find.text('Phone number or password is incorrect.'), findsNothing);
    });

    testWidgets('empty or short fields are checked first', (tester) async {
      await pumpScreen(tester, const FarmerSignInScreen());
      await tapText(tester, 'Sign In');
      expect(find.text('Enter a valid phone number.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);

      await fillIn(tester, '012', 'x');
      await tapText(tester, 'Sign In');
      expect(find.text('Enter a valid phone number.'), findsOneWidget);
      expect(backend.lastFarmerPhone, isNull);
    });

    testWidgets('a customer account is sent to customer sign-in', (
      tester,
    ) async {
      backend.addPhoneUser(phone, 'Fresh2026!', farmer: false);
      await pumpScreen(tester, const FarmerSignInScreen());
      await fillIn(tester, '012345678', 'Fresh2026!');
      await tapText(tester, 'Sign In');

      expect(find.text('This is a customer account'), findsOneWidget);
      await tapText(tester, 'Use another number');
      expect(find.byType(FarmerSignInScreen), findsOneWidget);
      expect(tester.widget<TextField>(field(0)).controller!.text, isEmpty);

      await fillIn(tester, '012345678', 'Fresh2026!');
      await tapText(tester, 'Sign In');
      await tapText(tester, 'Go to customer sign-in');
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(AuthSession.instance.isSignedIn, isFalse);
    });

    testWidgets('the country code can be changed', (tester) async {
      await pumpScreen(tester, const FarmerSignInScreen());
      await tapText(tester, '+855');
      expect(find.text('Choose country code'), findsOneWidget);
      await tapText(tester, 'Thailand');

      expect(find.text('+66'), findsOneWidget);
      await fillIn(tester, '0812345678', 'Fresh2026!');
      await tapText(tester, 'Sign In');
      expect(backend.lastFarmerPhone, '+66812345678');
    });

    testWidgets('fits a small phone', (tester) async {
      usePhone(tester, smallPhone);
      await tester.pumpWidget(const MaterialApp(home: FarmerSignInScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('farmer registration', () {
    const phone = '+85512345678';

    Future<void> fillRegister(
      WidgetTester tester, {
      String local = '012 345 678',
    }) async {
      await tester.enterText(field(0), 'Sokha Chea');
      await tester.enterText(field(1), local);
      await tester.enterText(field(2), 'Fresh2026!');
      await tester.enterText(field(3), 'Fresh2026!');
      await tester.pump();
      await tapText(tester, 'Create Account');
    }

    testWidgets('form → SMS code → account created → farmer home', (
      tester,
    ) async {
      await pumpScreen(tester, const FarmerRegisterScreen());
      expect(find.text('Start Selling'), findsOneWidget);
      await fillRegister(tester);

      expect(find.text('Verify Your Phone Number'), findsOneWidget);
      expect(find.text('+855 ** *** 678'), findsOneWidget);
      expect(find.text('FARMER · STEP 2 OF 2'), findsOneWidget);

      await enterCode(tester, backend.lastCode(phone, 'verify_phone')!);

      expect(find.text('Farm Account Created!'), findsOneWidget);
      expect(AuthSession.instance.user!.isFarmer, isTrue);
      expect(await AuthSession.instance.store.read(), isNotNull);

      await tapText(tester, 'Go to dashboard');
      expect(find.byType(FarmerHomeScreen), findsOneWidget);
      expect(find.text('Upload new product'), findsOneWidget);
    });

    testWidgets('without codes, the account is ready at once', (tester) async {
      backend.codesRequired = false;
      await pumpScreen(tester, const FarmerRegisterScreen());
      await fillRegister(tester);

      expect(find.text('Verify Your Phone Number'), findsNothing);
      expect(find.text('Farm Account Created!'), findsOneWidget);
      expect(AuthSession.instance.user!.isFarmer, isTrue);
    });

    testWidgets('fields are checked before sending', (tester) async {
      await pumpScreen(tester, const FarmerRegisterScreen());
      final button = find.widgetWithText(FilledButton, 'Create Account');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);

      await tester.enterText(field(0), 'S');
      await tester.enterText(field(1), '012');
      await tester.enterText(field(2), 'weak');
      await tester.enterText(field(3), 'other');
      await tester.pump();
      await tapText(tester, 'Create Account');

      expect(find.text('Enter your full name.'), findsOneWidget);
      expect(find.text('Enter a valid phone number.'), findsOneWidget);
      expect(
        find.text('Password doesn’t meet the requirements.'),
        findsOneWidget,
      );
      expect(find.text('Passwords don’t match.'), findsOneWidget);
      expect(backend.lastCode(phone, 'verify_phone'), isNull);
    });

    testWidgets('a registered number shows the server message', (tester) async {
      backend.addPhoneUser(phone, 'Fresh2026!');
      await pumpScreen(tester, const FarmerRegisterScreen());
      await fillRegister(tester);

      expect(
        find.text(
          'An account with this phone number already exists. Sign in instead.',
        ),
        findsOneWidget,
      );
      expect(find.byType(OtpScreen), findsNothing);
    });

    testWidgets('the code can come from the Telegram bot', (tester) async {
      final opened = <Uri>[];
      OtpScreen.openLink = (url) async {
        opened.add(url);
        return true;
      };
      addTearDown(() => OtpScreen.openLink = (url) async => false);
      await pumpScreen(tester, const FarmerRegisterScreen());
      await fillRegister(tester);

      await tapText(tester, 'Get code on Telegram');
      expect(backend.telegramCodeRequests, [phone]);
      expect(opened.single.toString(), 'https://t.me/FarmYerngBot?start=v_abc');
      expect(
        find.text(
          'In Telegram, tap Start, then “Share my phone number”. '
          'The bot sends your code.',
        ),
        findsOneWidget,
      );

      // Without Telegram on the phone, the SMS code still works.
      OtpScreen.openLink = (url) async => false;
      await tapText(tester, 'Get code on Telegram');
      expect(
        find.text('Could not open Telegram. Install it, or use the SMS code.'),
        findsOneWidget,
      );
      await enterCode(tester, backend.lastCode(phone, 'verify_phone')!);
      expect(find.text('Farm Account Created!'), findsOneWidget);
    });

    testWidgets('a wrong code says how many tries are left', (tester) async {
      await pumpScreen(tester, const FarmerRegisterScreen());
      await fillRegister(tester);
      final right = backend.lastCode(phone, 'verify_phone')!;
      await enterCode(tester, right == '000000' ? '111111' : '000000');

      expect(find.text('Incorrect code. 4 attempts left.'), findsOneWidget);
      expect(AuthSession.instance.isSignedIn, isFalse);
    });

    testWidgets('sign-in and sign-up link to each other', (tester) async {
      await pumpScreen(tester, const FarmerSignInScreen());
      await tapText(tester, 'Create Account');
      expect(find.byType(FarmerRegisterScreen), findsOneWidget);

      await tapText(tester, 'Sign In');
      expect(find.byType(FarmerSignInScreen), findsOneWidget);
    });

    testWidgets('an unverified farmer is asked for the code at sign-in', (
      tester,
    ) async {
      backend.addPhoneUser(phone, 'Fresh2026!', verified: false);
      await pumpScreen(tester, const FarmerSignInScreen());
      await tester.enterText(field(0), '012345678');
      await tester.enterText(field(1), 'Fresh2026!');
      await tapText(tester, 'Sign In');

      expect(find.text('Verify Your Phone Number'), findsOneWidget);
      await enterCode(tester, backend.lastCode(phone, 'verify_phone')!);
      expect(find.text('Farm Account Created!'), findsOneWidget);
    });

    testWidgets('fits a small phone', (tester) async {
      usePhone(tester, smallPhone);
      await tester.pumpWidget(const MaterialApp(home: FarmerRegisterScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('password recovery', () {
    testWidgets('reset with a code, then sign in with the new password', (
      tester,
    ) async {
      backend.addUser('dara@gmail.com', 'OldPass2026');
      usePhone(tester);
      await tester.pumpWidget(const MaterialApp(home: SignInScreen()));
      await tapText(tester, 'Forgot Password?');
      await tester.enterText(field(0), 'dara@gmail.com');
      await tapText(tester, 'Send Verification Code');

      expect(find.text('Enter Verification Code'), findsOneWidget);
      final code = backend.lastCode('dara@gmail.com', 'reset_password')!;

      await enterCode(tester, code == '000000' ? '111111' : '000000');
      expect(find.text('Incorrect code. 4 attempts left.'), findsOneWidget);

      await enterCode(tester, code);
      expect(find.text('Create New Password'), findsOneWidget);

      await tester.enterText(field(0), 'NewPass2026');
      await tester.enterText(field(1), 'NewPass2026');
      await tester.pump();
      await tapText(tester, 'Reset Password');
      expect(find.text('Password Reset Successful!'), findsOneWidget);

      await tapText(tester, 'Back to Login');
      expect(find.text('Welcome Back!'), findsOneWidget);

      await tester.enterText(field(0), 'dara@gmail.com');
      await tester.enterText(field(1), 'NewPass2026');
      await tapText(tester, 'Sign In');
      expect(onShop(), isTrue);
    });

    testWidgets('unregistered email gets the same confirmation', (
      tester,
    ) async {
      await pumpScreen(tester, const SignInScreen());
      await tapText(tester, 'Forgot Password?');
      await tester.enterText(field(0), 'nobody@gmail.com');
      await tapText(tester, 'Send Verification Code');

      expect(
        find.text(
          'If an account uses nobody@gmail.com, we’ve sent it a reset code.',
        ),
        findsOneWidget,
      );
      expect(backend.sentCodes, isEmpty);
    });
  });

  group('Google', () {
    testWidgets('successful Google sign-in opens the shop', (tester) async {
      await pumpScreen(tester, const SignInScreen());
      await tapText(tester, 'Google');

      expect(onShop(), isTrue);
      expect(find.text('Welcome to FarmYerng, Google User!'), findsOneWidget);
      expect(await AuthSession.instance.store.read(), isNotNull);
    });

    testWidgets('existing Google account says welcome back', (tester) async {
      backend.users['google.user@gmail.com'] = FakeUser(
        99,
        'Google User',
        'google.user@gmail.com',
        null,
        true,
      );
      await pumpScreen(tester, const SignInScreen());
      await tapText(tester, 'Google');

      expect(find.text('Welcome back, Google User!'), findsOneWidget);
    });

    testWidgets('cancelling the account picker stays put', (tester) async {
      google.token = null;
      await pumpScreen(tester, const SignInScreen());
      await tapText(tester, 'Google');

      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(AuthSession.instance.isSignedIn, isFalse);
    });

    testWidgets('invalid token is refused by the server', (tester) async {
      google.token = 'forged-token';
      await pumpScreen(tester, const SignInScreen());
      await tapText(tester, 'Google');

      expect(
        find.text('Google sign-in failed. Please try again.'),
        findsOneWidget,
      );
      expect(AuthSession.instance.isSignedIn, isFalse);
      expect(google.signOuts, 1);
    });

    testWidgets('Google errors are shown', (tester) async {
      google.error =
          'Google sign-in failed. Check your connection and try again.';
      await pumpScreen(tester, const RegisterScreen());
      await tapText(tester, 'Google');

      expect(
        find.text(
          'Google sign-in failed. Check your connection and try again.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('no connection during the server check', (tester) async {
      backend.offline = true;
      await pumpScreen(tester, const SignInScreen());
      await tapText(tester, 'Google');

      expect(
        find.text(
          'Could not reach the server. Check your internet connection.',
        ),
        findsOneWidget,
      );
    });
  });
}

/// Signs dara@gmail.com in on the fake backend and returns the token.
String _login(FakeAuthBackend backend) {
  final user = backend.users['dara@gmail.com']!;
  final token = '${user.id}|seed';
  backend.tokens[token] = user.email;
  return token;
}
