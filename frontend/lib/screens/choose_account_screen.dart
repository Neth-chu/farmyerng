import 'package:flutter/material.dart';

import '../main.dart';
import '../theme/brand.dart';
import '../widgets/farmer_picture.dart';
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

  @override
  Widget build(BuildContext context) {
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: _LanguageButton(
                      onTap: () => showComingSoon(context, 'Khmer'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const FadeUp(child: _Welcome()),
                  const SizedBox(height: 16),
                  _AccountCard(
                    picture: const _MangoPicture(),
                    title: 'Customer',
                    description:
                        'Buy fresh agricultural products directly from '
                        'farmers.',
                    action: 'Continue as Customer',
                    onTap: () => _customer(context),
                  ),
                  const SizedBox(height: 16),
                  _AccountCard(
                    picture: const FarmerPicture(),
                    title: 'Farmer',
                    description:
                        'Sell agricultural products and manage your farm '
                        'business.',
                    action: 'Continue as Farmer',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(
                          name: FarmerSignInScreen.routeName,
                        ),
                        builder: (_) => const FarmerSignInScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Already have an account? Choose its type, then sign in.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 18 / 13,
                      color: AuthColors.muted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 44,
                    child: TextButton(
                      onPressed: () => enterApp(context),
                      style: TextButton.styleFrom(
                        foregroundColor: AuthColors.linkStrong,
                        textStyle: const TextStyle(
                          fontFamily: Fonts.inter,
                          fontSize: 14,
                          height: 20 / 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Browse without an account'),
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

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Image.asset(
          'assets/images/logo.png',
          width: 112,
          height: 112,
          // The logo has a white background; multiply blends it into the
          // cream page as in the design.
          color: AuthColors.background,
          colorBlendMode: BlendMode.multiply,
          semanticLabel: 'FarmYerng logo',
        ),
        const SizedBox(height: 8),
        const Text(
          'Choose account type',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            height: 34 / 28,
            fontWeight: FontWeight.w700,
            color: AuthColors.label,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'How will you use FarmYerng?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            height: 22 / 15,
            color: AuthColors.muted,
          ),
        ),
      ],
    );
  }
}

/// White rounded card: picture, title and description, then a green button.
class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.picture,
    required this.title,
    required this.description,
    required this.action,
    required this.onTap,
  });

  final Widget picture;
  final String title;
  final String description;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AuthColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox.square(dimension: 76, child: picture),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 22,
                        height: 28 / 22,
                        fontWeight: FontWeight.w700,
                        color: AuthColors.label,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 22 / 15,
                        color: AuthColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: AuthColors.primary,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontFamily: Fonts.inter,
                  fontSize: 16,
                  height: 22 / 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(action),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mango on a pale yellow tile. Products use emoji across the app.
class _MangoPicture extends StatelessWidget {
  const _MangoPicture();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AuthColors.tileMango,
      child: Center(
        child: Text(
          '🥭',
          style: TextStyle(fontSize: 52, height: 1),
          semanticsLabel: 'Mango',
        ),
      ),
    );
  }
}

/// Grower art on a soft green tile, zoomed to the head and shoulders as in
/// the design (art spans 188.5% of the tile, offset −44.26% / −9%).
