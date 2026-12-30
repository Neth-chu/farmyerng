import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/brand.dart';

const _logoSize = 220.0;
const _popMs = 650; // logo pop-in
const _holdMs = 900; // how long the finished logo stays on screen
const _exitMs = 520; // overlay fade into the home screen
const _totalMs = _popMs + _holdMs + _exitMs;

const _easeOut = Cubic(0.22, 1, 0.36, 1);
// Gentle overshoot (~6%) instead of a spring, so the pop is the same on every launch.
const _popEase = Cubic(0.34, 1.35, 0.64, 1);

/// Full-screen overlay shown on top of [child] at launch:
/// 1. the logo pops in and a gold ring pulses out,
/// 2. app name and tagline slide up,
/// 3. the overlay fades and the logo zooms through, revealing [child].
class AnimatedSplash extends StatefulWidget {
  const AnimatedSplash({super.key, required this.child});

  final Widget child;

  @override
  State<AnimatedSplash> createState() => _AnimatedSplashState();
}

class _AnimatedSplashState extends State<AnimatedSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _visible = true;
  bool _started = false;
  Timer? _safety;

  // Interval helpers on the shared timeline.
  Interval _span(int startMs, int durMs, [Curve curve = Curves.linear]) =>
      Interval(startMs / _totalMs, (startMs + durMs) / _totalMs, curve: curve);

  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _ringOpacity;
  late final Animation<double> _ringScale;
  late final Animation<double> _text;
  late final Animation<double> _overlay;

  @override
  void initState() {
    super.initState();
    _c =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: _totalMs),
        )..addStatusListener((s) {
          if (s == AnimationStatus.completed) _hide();
        });

    _logoOpacity = CurvedAnimation(parent: _c, curve: _span(0, 300, _easeOut));
    _logoScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.6, end: 1.0).chain(CurveTween(curve: _popEase)),
        weight: _popMs.toDouble(),
      ),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: _holdMs.toDouble()),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.15,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: _exitMs.toDouble(),
      ),
    ]).animate(_c);
    _ringOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween(0.0), weight: 250),
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.5), weight: 150),
      TweenSequenceItem(
        tween: Tween(begin: 0.5, end: 0.0).chain(CurveTween(curve: _easeOut)),
        weight: 750,
      ),
      TweenSequenceItem(
        tween: ConstantTween(0.0),
        weight: (_totalMs - 1150).toDouble(),
      ),
    ]).animate(_c);
    _ringScale = Tween(
      begin: 0.6,
      end: 1.7,
    ).animate(CurvedAnimation(parent: _c, curve: _span(250, 900, _easeOut)));
    _text = CurvedAnimation(parent: _c, curve: _span(320, 480, _easeOut));
    _overlay = Tween(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _c,
        curve: _span(_popMs + _holdMs, _exitMs, Curves.easeInOutQuad),
      ),
    );

    // Safety net: never let the splash trap the user.
    _safety = Timer(const Duration(seconds: 6), _hide);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Start only once the logo is decoded, so it never appears half-way in.
    precacheImage(
      const AssetImage('assets/images/logo.png'),
      context,
    ).whenComplete(() {
      if (!mounted) return;
      if (MediaQuery.of(context).disableAnimations) {
        _c.value = (_popMs + _holdMs) / _totalMs;
      }
      _c.forward();
    });
  }

  void _hide() {
    if (mounted && _visible) setState(() => _visible = false);
  }

  @override
  void dispose() {
    _safety?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_visible)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => Opacity(
                    opacity: _overlay.value,
                    child: ColoredBox(
                      color: Colors.white,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox.square(
                            dimension: _logoSize,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Opacity(
                                  opacity: _ringOpacity.value,
                                  child: Transform.scale(
                                    scale: _ringScale.value,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Brand.gold,
                                          width: 3,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Opacity(
                                  opacity: _logoOpacity.value,
                                  child: Transform.scale(
                                    scale: _logoScale.value,
                                    child: Image.asset(
                                      'assets/images/logo.png',
                                      width: _logoSize,
                                      height: _logoSize,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 28),
                          Opacity(
                            opacity: _text.value,
                            child: Transform.translate(
                              offset: Offset(0, (1 - _text.value) * 16),
                              child: const Column(
                                children: [
                                  Text(
                                    'FarmYerng',
                                    style: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                      color: Brand.green,
                                      letterSpacing: 0.5,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'From our farms to your hands',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: Brand.brown,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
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
          ),
      ],
    );
  }
}
