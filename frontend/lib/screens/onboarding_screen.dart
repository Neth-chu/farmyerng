import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/brand.dart';
import '../widgets/fade_up.dart';
import '../widgets/start_button.dart';
import 'choose_account_screen.dart';

class _Step {
  const _Step(this.image, this.title, this.khmer, this.badge);
  final String image;
  final String title;
  final String khmer;
  final String badge;
}

const _steps = [
  _Step(
    'assets/images/onboarding/harvest.png',
    'Shop the harvest',
    'បន្លែ និងផ្លែឈើតាមរដូវ',
    'Find seasonal produce from local farms.',
  ),
  _Step(
    'assets/images/onboarding/grower.png',
    'Meet your growers',
    'ស្គាល់កសិករក្នុងតំបន់',
    'Get to know who grows your food.',
  ),
  _Step(
    'assets/images/onboarding/delivery.png',
    'Fresh to your door',
    'ពីចម្ការដល់ដៃអ្នក',
    'Order fresh produce when you need it.',
  ),
];

/// Figma "Start" onboarding: three swipeable intro pages.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;

  bool get _isLast => _index == _steps.length - 1;

  void _next() {
    if (_isLast) {
      Navigator.of(context).pushReplacement(ChooseAccountTypeScreen.route());
    } else {
      _pages.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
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
                padding: const EdgeInsets.fromLTRB(36, 40, 36, 48),
                child: Column(
                  children: [
                    const _BrandHeader(),
                    Expanded(
                      child: PageView.builder(
                        controller: _pages,
                        itemCount: _steps.length,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (_, i) =>
                            _StepView(step: _steps[i], active: i == _index),
                      ),
                    ),
                    _Progress(index: _index),
                    const SizedBox(height: 22),
                    StartButton(
                      label: _isLast ? 'Get Started' : 'Next',
                      onTap: _next,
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

class _GoldDot extends StatelessWidget {
  const _GoldDot();

  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset('assets/icons/gold_accent.svg', width: 7, height: 7);
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _GoldDot(),
          SizedBox(width: 8),
          Text(
            'FarmYerng',
            style: TextStyle(
              fontSize: 18,
              height: 24 / 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.35,
              color: StartColors.brandText,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepView extends StatelessWidget {
  const _StepView({required this.step, required this.active});

  final _Step step;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // 352×350 illustration; shrinks on short screens.
        Flexible(
          flex: 3,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 352, maxHeight: 350),
            child: FadeUp(
              play: active,
              child: Image.asset(step.image, fit: BoxFit.contain),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Laid out at the design width, then scaled down on small phones.
        Flexible(
          flex: 2,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 358,
              child: FadeUp(
                play: active,
                fromOpacity: 0.52,
                distance: 8,
                begin: 0.05,
                end: 0.35,
                child: Column(
                  children: [
                    Text(
                      step.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 36,
                        height: 44 / 36,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.9,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      step.khmer,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: Fonts.bayon,
                        fontSize: 25,
                        height: 39 / 25,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      constraints: const BoxConstraints(minWidth: 276),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: StartColors.badge,
                        borderRadius: BorderRadius.circular(90),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const _GoldDot(),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              step.badge,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                height: 20 / 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${index + 1} of ${_steps.length}',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < _steps.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: i == index ? 25 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: i == index ? StartColors.beige : StartColors.dot,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
