import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../main.dart';
import '../theme/brand.dart';
import '../widgets/auth/auth_controls.dart';
import '../widgets/auth/auth_layout.dart';
import '../widgets/fade_up.dart';
import 'auth/farmer_sign_in_screen.dart';
import 'auth/sign_in_screen.dart';

/// Figma "Accounts · Choose account type": customer or farmer, or browse as
/// a guest. Shown after the intro, after signing out, and from
/// "Switch account type" on the sign-in screens.
class ChooseAccountTypeScreen extends StatelessWidget {
  const ChooseAccountTypeScreen({super.key});

  static const routeName = '/choose-account';

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: routeName),
    builder: (_) => const ChooseAccountTypeScreen(),
  );

  /// Opens this screen as the only one on the stack.
  static void open(BuildContext context) {
    Navigator.of(
      context,
      rootNavigator: true,
    ).pushAndRemoveUntil(route(), (_) => false);
  }

  void _customer(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: SignInScreen.routeName),
        builder: (_) => const SignInScreen(),
      ),
    );
  }

  void _farmer(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: FarmerSignInScreen.routeName),
        builder: (_) => const FarmerSignInScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.background,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                // Fills tall phones so the guest link sits at the bottom;
                // short phones scroll.
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0, box.maxHeight - 24),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _TopBar(
                            onLanguage: () => showComingSoon(context, 'Khmer'),
                          ),
                          const SizedBox(height: 28),
                          const FadeUp(child: _Heading()),
                          const SizedBox(height: 24),
                          FadeUp(
                            begin: 0.05,
                            end: 0.36,
                            child: _AccountCard(
                              color: AuthColors.tileMango,
                              picture: const _BasketPicture(),
                              title: 'Customer',
                              description:
                                  'Buy fresh agricultural products directly '
                                  'from farmers.',
                              action: 'Continue as Customer',
                              onTap: () => _customer(context),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FadeUp(
                            begin: 0.1,
                            end: 0.41,
                            child: _AccountCard(
                              color: AuthColors.tileFarmer,
                              picture: Image.asset(
                                'assets/images/accounts/farmer.png',
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                              title: 'Farmer',
                              description:
                                  'Sell agricultural products and manage your '
                                  'farm business.',
                              action: 'Continue as Farmer',
                              onTap: () => _farmer(context),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: _GuestFooter(onBrowse: () => enterApp(context)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Crest and name on the left, as on the sign-in screens; language right.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.onLanguage});

  final VoidCallback onLanguage;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(
          'assets/images/crest.png',
          width: 37,
          height: 37,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'FarmYerng',
            style: TextStyle(
              fontSize: 17,
              height: 22 / 17,
              fontWeight: FontWeight.w700,
              color: AuthColors.heading,
            ),
          ),
        ),
        _LanguageButton(onTap: onLanguage),
      ],
    );
  }
}

/// White 44px pill with a globe and "ខ្មែរ".
class _LanguageButton extends StatelessWidget {
  const _LanguageButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Switch to Khmer',
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        shape: const StadiumBorder(
          side: BorderSide(color: AuthColors.cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: const SizedBox(
            height: 44,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AuthIcon('globe', size: 18),
                  SizedBox(width: 6),
                  Text(
                    'ខ្មែរ',
                    style: TextStyle(
                      fontSize: 14,
                      height: 20 / 14,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.linkStrong,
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

class _Heading extends StatelessWidget {
  const _Heading();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose account type',
          style: TextStyle(
            fontSize: 32,
            height: 38 / 32,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            color: AuthColors.heading,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'How will you use FarmYerng?',
          style: TextStyle(
            fontSize: 16,
            height: 24 / 16,
            color: AuthColors.body,
          ),
        ),
      ],
    );
  }
}

/// Tinted card, tappable anywhere: text beside the picture, then the action
/// on a green strip.
class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.color,
    required this.picture,
    required this.title,
    required this.description,
    required this.action,
    required this.onTap,
  });

  final Color color;
  final Widget picture;
  final String title;
  final String description;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AuthColors.cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 24,
                              height: 30 / 24,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: AuthColors.heading,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            description,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 22 / 15,
                              color: AuthColors.body,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 4,
                      child: AspectRatio(aspectRatio: 1, child: picture),
                    ),
                  ],
                ),
              ),
              Ink(
                color: AuthColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 15,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        action,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 22 / 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 22,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The splash basket, enlarged to trim the empty margin around the art.
class _BasketPicture extends StatelessWidget {
  const _BasketPicture();

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: 1.42,
      child: Image.asset(
        'assets/images/splash_basket.png',
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// Sign-in hint and the way in without an account.
class _GuestFooter extends StatelessWidget {
  const _GuestFooter({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Already have an account? Choose its type, then sign in.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 18 / 13,
            color: AuthColors.muted,
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: onBrowse,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: AuthColors.linkStrong,
            side: const BorderSide(color: AuthColors.border),
            shape: const StadiumBorder(),
            textStyle: const TextStyle(
              fontFamily: Fonts.inter,
              fontSize: 15,
              height: 20 / 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: const Text('Browse without an account'),
        ),
      ],
    );
  }
}
