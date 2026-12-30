import 'package:flutter/material.dart';

/// Entrance from the Figma motion spec: fades from [fromOpacity] and rises
/// [distance] px with ease-out. [begin]/[end] are fractions of a 2s timeline.
class FadeUp extends StatefulWidget {
  const FadeUp({
    super.key,
    required this.child,
    this.fromOpacity = 0.32,
    this.distance = 24,
    this.begin = 0,
    this.end = 0.31,
    this.play = true,
  });

  final Widget child;
  final double fromOpacity;
  final double distance;
  final double begin;
  final double end;

  /// Restarts the animation each time this flips to true.
  final bool play;

  @override
  State<FadeUp> createState() => _FadeUpState();
}

class _FadeUpState extends State<FadeUp> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(widget.begin, widget.end, curve: Curves.easeOut),
  );

  @override
  void initState() {
    super.initState();
    if (widget.play) _c.forward();
  }

  @override
  void didUpdateWidget(FadeUp old) {
    super.didUpdateWidget(old);
    if (widget.play && !old.play) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: widget.fromOpacity + (1 - widget.fromOpacity) * _t.value,
        child: Transform.translate(
          offset: Offset(0, widget.distance * (1 - _t.value)),
          child: child,
        ),
      ),
    );
  }
}
