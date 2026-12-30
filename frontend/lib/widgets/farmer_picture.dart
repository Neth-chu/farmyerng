import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// The Cambodian grower illustration on its soft green tile, cropped the
/// way the Figma "Photo/farmer" component crops it. Fills its parent, which
/// should be square.
class FarmerPicture extends StatelessWidget {
  const FarmerPicture({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AuthColors.tileFarmer,
      child: LayoutBuilder(
        builder: (context, box) {
          final s = box.maxWidth;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: -0.4426 * s,
                top: -0.09 * s,
                width: 1.8852 * s,
                height: 1.8745 * s,
                child: Image.asset(
                  'assets/images/accounts/farmer.png',
                  fit: BoxFit.fill,
                  semanticLabel: 'Farmer',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
