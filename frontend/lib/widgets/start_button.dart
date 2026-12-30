import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// 344×59 beige pill used on the splash and onboarding screens.
class StartButton extends StatelessWidget {
  const StartButton({
    super.key,
    required this.label,
    required this.onTap,
    this.textColor = StartColors.buttonText,
  });

  final String label;
  final VoidCallback onTap;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 344,
      height: 59,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: StartColors.beige,
          foregroundColor: textColor,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: Fonts.inter,
            fontSize: 20,
            height: 26 / 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
