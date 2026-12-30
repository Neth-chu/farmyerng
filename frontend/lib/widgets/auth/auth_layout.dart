import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/brand.dart';

/// Page frame shared by every customer sign-in screen (Figma "Auth content"):
/// cream background, 28px side padding, header, then [children] with 17px gaps.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.stage,
    required this.title,
    required this.guidance,
    required this.children,
    this.showBack = false,
    this.emblem,
    this.centered = false,
    this.titleSize = 35,
    this.headerGap = 12,
  });

  /// Text in the pill at the top right, e.g. "CUSTOMER · SIGN IN".
  final String stage;
  final String title;
  final String guidance;
  final List<Widget> children;

  /// Back button instead of the FarmYerng crest.
  final bool showBack;

  /// Optional icon tile above the heading.
  final Widget? emblem;

  /// Centre the emblem and heading (success screen).
  final bool centered;
  final double titleSize;
  final double headerGap;

  @override
  Widget build(BuildContext context) {
    final align = centered
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;
    final textAlign = centered ? TextAlign.center : TextAlign.start;
    return Scaffold(
      backgroundColor: AuthColors.background,
      body: SafeArea(
        // Anchored to the top: centring vertically left a large empty band
        // above the header on tall phones.
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BrandBar(stage: stage, showBack: showBack),
                  SizedBox(height: headerGap),
                  if (emblem != null) ...[
                    Align(
                      alignment: centered
                          ? Alignment.center
                          : Alignment.centerLeft,
                      child: emblem,
                    ),
                    SizedBox(height: headerGap),
                  ],
                  Column(
                    crossAxisAlignment: align,
                    children: [
                      Text(
                        title,
                        textAlign: textAlign,
                        style: TextStyle(
                          fontSize: titleSize,
                          height: (titleSize == 35 ? 40 : 37) / titleSize,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1.13,
                          color: AuthColors.heading,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        guidance,
                        textAlign: textAlign,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 21 / 14,
                          color: AuthColors.body,
                        ),
                      ),
                    ],
                  ),
                  for (final child in children) ...[
                    const SizedBox(height: 17),
                    child,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandBar extends StatelessWidget {
  const _BrandBar({required this.stage, required this.showBack});

  final String stage;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (showBack)
          Semantics(
            button: true,
            label: 'Back',
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(
                side: BorderSide(color: AuthColors.border),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.of(context).maybePop(),
                child: SizedBox.square(
                  dimension: 41,
                  child: Center(child: AuthIcon('back', size: 19)),
                ),
              ),
            ),
          )
        else
          Image.asset('assets/images/crest.png', width: 37, height: 37),
        const SizedBox(width: 8),
        const Text(
          'FarmYerng',
          style: TextStyle(
            fontSize: 17,
            height: 22 / 17,
            fontWeight: FontWeight.w700,
            color: AuthColors.heading,
          ),
        ),
        const SizedBox(width: 12),
        // The stage pill sits on the right and only it shrinks if space is short.
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AuthColors.chip,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                stage,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  height: 14 / 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.65,
                  color: AuthColors.heading,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// SVG icon from assets/icons, drawn at the size the design uses.
class AuthIcon extends StatelessWidget {
  const AuthIcon(this.name, {super.key, required this.size, this.color});

  final String name;
  final double size;

  /// Recolours the icon; leave null to keep the design's colours.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/icons/$name.svg',
      width: size,
      height: size,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color!, BlendMode.srcIn),
    );
  }
}

/// Soft green tile holding a feature icon (message, key, shield, lock, check).
class AuthEmblem extends StatelessWidget {
  const AuthEmblem(this.icon, {super.key, this.large = false});

  final String icon;

  /// 86px tile used on the success screen, otherwise 60px.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final size = large ? 86.0 : 60.0;
    return Padding(
      padding: large
          ? const EdgeInsets.only(top: 39, bottom: 9)
          : const EdgeInsets.only(top: 3),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AuthColors.soft,
          borderRadius: BorderRadius.circular(large ? 28 : 20),
        ),
        child: AuthIcon(icon, size: large ? 48 : 31),
      ),
    );
  }
}
