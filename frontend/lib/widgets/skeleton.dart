import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// Placeholder shapes shown while data loads. Every [Bone] inside pulses
/// together; they stay still when the phone asks for less motion.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child, this.label = 'Loading'});

  final Widget child;

  /// Read by screen readers instead of the shapes; null reads nothing.
  final String? label;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      excludeSemantics: true,
      child: IgnorePointer(
        child: _Pulse(animation: _pulse, child: widget.child),
      ),
    );
  }
}

class _Pulse extends InheritedWidget {
  const _Pulse({required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(_Pulse old) => animation != old.animation;
}

/// One grey shape. Without a [width] or [height] it fills the space it gets.
class Bone extends StatelessWidget {
  const Bone({super.key, this.width, this.height, this.radius = 8});

  const Bone.circle(double size, {super.key})
    : width = size,
      height = size,
      radius = size / 2;

  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final pulse =
        context.dependOnInheritedWidgetOfExactType<_Pulse>()?.animation ??
        kAlwaysDismissedAnimation;
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, _) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Color.lerp(
            Brand.skeleton,
            Brand.skeletonLight,
            Curves.easeInOut.transform(pulse.value),
          ),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

/// The white bordered card most lists use, holding [child] shapes.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
  }
}

/// Lines of text: each is a share of the width, e.g. `[0.7, 0.4]`.
class SkeletonLines extends StatelessWidget {
  const SkeletonLines(this.widths, {super.key, this.height = 14, this.gap = 8});

  final List<double> widths;
  final double height;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, width) in widths.indexed) ...[
          if (i > 0) SizedBox(height: gap),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: width,
            child: Bone(height: height),
          ),
        ],
      ],
    );
  }
}

/// `loadingBuilder` for [Image.network]: a pulsing block until it arrives.
Widget skeletonImage(
  BuildContext context,
  Widget child,
  ImageChunkEvent? progress,
) => progress == null
    ? child
    : const Skeleton(label: null, child: Bone(radius: 0));
