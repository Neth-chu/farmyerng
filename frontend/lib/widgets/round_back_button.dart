import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/brand.dart';

/// 41px white circle with the green back arrow (Figma "Back action").
class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key, required this.label, this.onPressed});

  /// Read by screen readers, e.g. "Back to cart".
  final String label;

  /// Defaults to closing the current page.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Brand.card,
        shape: const CircleBorder(
          side: BorderSide(color: CheckoutColors.backBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed ?? () => Navigator.of(context).maybePop(),
          child: SizedBox.square(
            dimension: 41,
            child: Center(
              child: SvgPicture.asset(
                'assets/icons/back.svg',
                width: 19,
                height: 19,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
