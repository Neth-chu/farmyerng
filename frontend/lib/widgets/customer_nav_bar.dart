import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/brand.dart';

enum CustomerTab {
  home('Home'),
  categories('Categories'),
  cart('Cart'),
  orders('Orders'),
  profile('Profile');

  const CustomerTab(this.label);
  final String label;
}

/// Figma "Customer navigation": a floating pill over a soft fade, which
/// slides up into place when it first appears. Use with
/// `Scaffold.extendBody` so the page scrolls behind it.
class CustomerNavBar extends StatelessWidget {
  const CustomerNavBar({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final CustomerTab? selected;
  final ValueChanged<CustomerTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final bottom = math.max(MediaQuery.paddingOf(context).bottom, 14.0);
    final width = math.min(368.0, MediaQuery.sizeOf(context).width - 24);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [CustomerNavColors.fadeTop, CustomerNavColors.fadeBottom],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: 8, bottom: bottom),
        child: Center(
          heightFactor: 1,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOut,
            builder: (context, t, child) => Opacity(
              opacity: 0.55 + 0.45 * t,
              child: Transform.translate(
                offset: Offset(0, 14 * (1 - t)),
                child: child,
              ),
            ),
            child: _Pill(width: width, selected: selected, onSelect: onSelect),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.width,
    required this.selected,
    required this.onSelect,
  });

  final double width;
  final CustomerTab? selected;
  final ValueChanged<CustomerTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(32);
    return Container(
      width: width,
      height: 62,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: CustomerNavColors.shadow,
            offset: Offset(0, 10),
            blurRadius: 17,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: CustomerNavColors.pill,
              borderRadius: radius,
              border: Border.all(color: CustomerNavColors.pillBorder, width: 2),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final tab in CustomerTab.values)
                  Flexible(
                    child: _Tab(
                      tab: tab,
                      selected: tab == selected,
                      onTap: () => onSelect(tab),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.tab, required this.selected, required this.onTap});

  final CustomerTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = 'customer_nav_${tab.name}${selected ? '_on' : ''}';
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          width: 72,
          height: 54,
          decoration: BoxDecoration(
            color: selected ? CustomerNavColors.selected : Colors.transparent,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset('assets/icons/$icon.svg', width: 21, height: 21),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: CustomerNavColors.label,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
