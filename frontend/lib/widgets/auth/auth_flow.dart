import 'package:flutter/material.dart';

import '../../data/auth_api.dart';
import '../../data/auth_session.dart';
import '../../data/catalog_api.dart' show ApiException;
import '../../data/google_auth.dart';
import '../../main.dart';
import '../../screens/auth/farmer_registration_success_screen.dart';
import '../../screens/choose_account_screen.dart';
import '../../theme/brand.dart';

/// Saves the session, opens the shop (or the farmer home) and greets.
Future<void> completeSignIn(
  BuildContext context,
  AuthResult result, {
  bool remember = true,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  await AuthSession.instance.signIn(
    token: result.token,
    user: result.user,
    remember: remember,
  );
  if (!context.mounted) return;
  enterApp(context);
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        result.isNewUser
            ? 'Welcome to FarmYerng, ${result.user.name}!'
            : 'Welcome back, ${result.user.name}!',
      ),
    ),
  );
}

/// Saves a new farmer's session and shows "Farm Account Created!".
Future<void> completeFarmerSignUp(
  BuildContext context,
  AuthResult result, {
  bool remember = true,
}) async {
  final navigator = Navigator.of(context);
  await AuthSession.instance.signIn(
    token: result.token,
    user: result.user,
    remember: remember,
  );
  navigator.pushAndRemoveUntil(
    MaterialPageRoute<void>(
      builder: (_) => const FarmerRegistrationSuccessScreen(),
    ),
    (_) => false,
  );
}

void showAuthMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Google account picker → backend check → signed in.
/// Cancelling the picker just returns.
Future<void> continueWithGoogle(BuildContext context) async {
  final String? idToken;
  try {
    idToken = await GoogleAuth.instance.signIn();
  } on ApiException catch (e) {
    if (context.mounted) showAuthMessage(context, e.message);
    return;
  }
  if (idToken == null || !context.mounted) return;

  final navigator = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(
        child: CircularProgressIndicator(color: AuthColors.primary),
      ),
    ),
  );
  try {
    final result = await AuthApi.instance.google(idToken);
    navigator.pop();
    if (context.mounted) await completeSignIn(context, result);
  } on ApiException catch (e) {
    navigator.pop();
    // Let the person pick a different account next time.
    await GoogleAuth.instance.signOut();
    if (context.mounted) showAuthMessage(context, e.message);
  }
}

/// Checks the saved token with the server. True when still signed in.
Future<bool> restoreSession() async {
  final session = AuthSession.instance;
  final token = await session.savedToken();
  if (token == null) return false;
  try {
    final user = await AuthApi.instance.me(token);
    await session.signIn(token: token, user: user);
    return true;
  } on AuthApiException catch (e) {
    // Revoked or expired: forget it. Offline: keep it for the next launch.
    if (e.status == 401) await session.signOut();
    return false;
  }
}

/// Revokes the token on the server (best effort) and returns to
/// Choose account type.
Future<void> signOut(BuildContext context) async {
  final session = AuthSession.instance;
  final token = session.token;
  final navigator = Navigator.of(context, rootNavigator: true);
  if (token != null) {
    try {
      await AuthApi.instance.logout(token);
    } on ApiException {
      // Signed out on this phone regardless.
    }
  }
  await GoogleAuth.instance.signOut();
  await session.signOut();
  navigator.pushAndRemoveUntil(ChooseAccountTypeScreen.route(), (_) => false);
}
