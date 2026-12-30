import 'package:flutter/material.dart';

import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_layout.dart';
import 'sign_in_screen.dart';

/// Figma "Auth 07 · Password reset success".
class ResetSuccessScreen extends StatelessWidget {
  const ResetSuccessScreen({super.key});

  void _backToLogin(BuildContext context) {
    final nav = Navigator.of(context);
    var found = false;
    nav.popUntil((route) {
      if (route.settings.name == SignInScreen.routeName) found = true;
      return found || route.isFirst;
    });
    if (!found) {
      nav.pushReplacement(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: SignInScreen.routeName),
          builder: (_) => const SignInScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backToLogin(context);
      },
      child: AuthScaffold(
        stage: 'CUSTOMER · RESET DONE',
        emblem: const AuthEmblem('check', large: true),
        centered: true,
        titleSize: 32,
        title: 'Password Reset Successful!',
        guidance:
            'Your password has been updated successfully. You can now sign in '
            'with your new password.',
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 13),
            child: AuthPrimaryButton(
              label: 'Back to Login',
              onPressed: () => _backToLogin(context),
            ),
          ),
          const AuthNote(
            'Your account is secure. Thank you!',
            icon: 'success',
            success: true,
          ),
        ],
      ),
    );
  }
}
