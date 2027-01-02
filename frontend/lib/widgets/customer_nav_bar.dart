import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/brand.dart';

const _selectionDuration = Duration(milliseconds: 280);
const _selectionCurve = Curves.easeInOutCubic;

enum CustomerTab {
  home('Home'),
  categories('Categories'),
  cart('Cart'),
  orders('Orders'),
  profile('Profile');

  const CustomerTab(this.label);
  final String label;
}

/// Set by [openTab]; AppTabs shows the tab and clears it.
final requestedTab = ValueNotifier<CustomerTab?>(null);

/// Closes the pages above the customer app and shows [tab].
void openTab(BuildContext context, CustomerTab tab) {
  requestedTab.value = tab;
  Navigator.of(context).popUntil((route) => route.isFirst);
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
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 320),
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
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  top: 2,
                  bottom: 2,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: selected == null ? 0 : 1,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : _selectionDuration,
                      child: AnimatedAlign(
                        alignment: Alignment(
                          -1 +
                              2 *
                                  (selected?.index ?? 0) /
                                  (CustomerTab.values.length - 1),
                          0,
                        ),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : _selectionDuration,
                        curve: _selectionCurve,
                        child: FractionallySizedBox(
                          widthFactor: 1 / CustomerTab.values.length,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: CustomerNavColors.selected,
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final tab in CustomerTab.values)
                      Expanded(
                        child: _Tab(
                          tab: tab,
                          selected: tab == selected,
                          onTap: () => onSelect(tab),
                        ),
                      ),
                  ],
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
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _selectionDuration;
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: 21,
                child: Stack(
                  children: [
                    for (final active in [false, true])
                      AnimatedOpacity(
                        opacity: selected == active ? 1 : 0,
                        duration: duration,
                        curve: _selectionCurve,
                        child: SvgPicture.asset(
                          'assets/icons/customer_nav_${tab.name}${active ? '_on' : ''}.svg',
                          width: 21,
                          height: 21,
                        ),
                      ),
                  ],
                ),
              ),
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
