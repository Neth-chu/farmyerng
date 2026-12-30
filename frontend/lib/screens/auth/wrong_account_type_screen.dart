import 'package:flutter/material.dart';

import '../../theme/brand.dart';
import '../../widgets/auth/auth_layout.dart';
import 'sign_in_screen.dart';

/// Figma "Farmer · Wrong account type": the number used on the farmer
/// sign-in belongs to a customer. Pops `true` for "Use another number".
class WrongAccountTypeScreen extends StatelessWidget {
  const WrongAccountTypeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const buttonText = TextStyle(
      fontFamily: Fonts.inter,
      fontSize: 16,
      height: 22 / 16,
      fontWeight: FontWeight.w600,
    );
    return Scaffold(
      backgroundColor: AuthColors.background,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 110, 10, 10),
                    child: Column(
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: AuthColors.tileMango,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          alignment: Alignment.center,
                          child: const AuthIcon('person_large', size: 46),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'This is a customer account',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 28,
                            height: 34 / 28,
                            fontWeight: FontWeight.w700,
                            color: AuthColors.label,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'The phone number you used belongs to a customer '
                          'account. Sign in as a customer to continue.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            height: 22 / 15,
                            color: AuthColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(
                            name: SignInScreen.routeName,
                          ),
                          builder: (_) => const SignInScreen(),
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AuthColors.primary,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        textStyle: buttonText,
                      ),
                      child: const Text('Go to customer sign-in'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 54,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AuthColors.linkStrong,
                        side: const BorderSide(color: AuthColors.cardBorder),
                        shape: const StadiumBorder(),
                        textStyle: buttonText,
                      ),
                      child: const Text('Use another number'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
