import 'package:flutter/material.dart';

import '../../main.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_layout.dart';

/// Figma "Farmer registration success": shown once the phone is verified.
class FarmerRegistrationSuccessScreen extends StatelessWidget {
  const FarmerRegistrationSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) enterApp(context);
      },
      child: AuthScaffold(
        stage: 'FARMER · READY',
        emblem: const AuthEmblem('check', large: true),
        centered: true,
        titleSize: 32,
        title: 'Farm Account Created!',
        guidance:
            'Your farmer account is ready. You can add your first product now.',
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 13),
            child: AuthPrimaryButton(
              label: 'Go to dashboard',
              onPressed: () => enterApp(context),
            ),
          ),
          const AuthNote(
            'Saved as a farmer account.',
            icon: 'success',
            success: true,
          ),
        ],
      ),
    );
  }
}
