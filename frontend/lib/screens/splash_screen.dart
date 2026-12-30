import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../main.dart';
import '../theme/brand.dart';
import '../widgets/auth/auth_flow.dart';
import '../widgets/fade_up.dart';
import '../widgets/start_button.dart';
import 'onboarding_screen.dart';

/// Figma "Start · Splash_screen": basket crest, bilingual name, Get Started.
///
/// While the art animates in, checks for a saved sign-in: signed-in
/// customers go straight to the shop, everyone else gets "Get Started".
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.restore = restoreSession});

  /// Returns true when a saved session is still valid. Replaced in tests.
  final Future<bool> Function() restore;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    // Let the entrance animation play even when the check is instant.
    final results = await Future.wait([
      widget.restore().catchError((_) => false),
      Future<void>.delayed(const Duration(milliseconds: 900)).then((_) => true),
    ]);
    if (!mounted) return;
    if (results.first) {
      enterApp(context);
    } else {
      setState(() => _checking = false);
    }
  }

  void _getStarted() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: StartColors.gradient),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 0, 0, 48),
                child: Column(
                  children: [
                    const Spacer(flex: 2),
                    // Basket art, 426×436 in the design; shrinks on short screens.
                    Flexible(
                      flex: 12,
                      child: FadeUp(
                        child: Image.asset(
                          'assets/images/splash_basket.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -20),
                      child: const _Branding(),
                    ),
                    const Spacer(flex: 3),
                    SizedBox(
                      height: 59,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _checking
                            ? const Center(
                                key: ValueKey('checking'),
                                child: SizedBox.square(
                                  dimension: 30,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: Colors.white,
                                    semanticsLabel: 'Loading',
                                  ),
                                ),
                              )
                            : StartButton(
                                key: const ValueKey('start'),
                                label: 'Get Started',
                                textColor: StartColors.splashButtonText,
                                onTap: _getStarted,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Branding extends StatelessWidget {
  const _Branding();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'FarmYerng',
          style: TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const Text(
          'ចម្ការយើង - ពីចម្ការដល់ដៃអ្នក',
          style: TextStyle(
            fontFamily: Fonts.bayon,
            fontSize: 20,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: 320,
          height: 47,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: StartColors.badge,
            borderRadius: BorderRadius.circular(90),
          ),
          child: Row(
            children: [
              const SizedBox(width: 24),
              SvgPicture.asset(
                'assets/icons/splash_dot.svg',
                width: 12,
                height: 10,
              ),
              const SizedBox(width: 9),
              const Flexible(
                child: Text(
                  'Fresh On-Demand Ecosystem',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
