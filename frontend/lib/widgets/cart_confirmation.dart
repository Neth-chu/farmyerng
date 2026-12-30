import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// A brief confirmation shared by all customer Add to Cart buttons.
void showCartConfirmation(BuildContext context, {required String message}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Brand.greenDark,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        duration: const Duration(seconds: 2),
        showCloseIcon: true,
        closeIconColor: Brand.card,
        content: Row(
          children: [
            TweenAnimationBuilder<double>(
              key: UniqueKey(),
              tween: Tween(begin: reduceMotion ? 1 : 0.5, end: 1),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 450),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: const CircleAvatar(
                radius: 20,
                backgroundColor: Brand.greenSoft,
                child: Icon(Icons.check_rounded, color: Brand.greenDark),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Added to cart!',
                    style: TextStyle(
                      color: Brand.card,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(message, style: const TextStyle(color: Brand.card)),
                ],
              ),
            ),
          ],
        ),
      ),
      snackBarAnimationStyle: reduceMotion
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: Duration(milliseconds: 300),
              reverseDuration: Duration(milliseconds: 200),
            ),
    );
}
