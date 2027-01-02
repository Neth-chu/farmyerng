import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/brand.dart';

/// The cream page with its header, shared by the notification
/// screens.
class NotificationPage extends StatelessWidget {
  const NotificationPage({
    super.key,
    required this.title,
    required this.backLabel,
    required this.children,
    this.actions = const [],
    this.onRefresh,
  });

  final String title;
  final String backLabel;
  final List<Widget> actions;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        30 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            spacing: 8,
            children: [
              HeaderButton(
                icon: 'notif_back',
                label: backLabel,
                onTap: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 22,
                      height: 28 / 22,
                      fontWeight: FontWeight.w700,
                      color: SellerColors.text,
                    ),
                  ),
                ),
              ),
              ...actions,
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...children,
      ],
    );
    return Theme(
      data: designText(Theme.of(context)),
      child: Scaffold(
        backgroundColor: Brand.cream,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: onRefresh == null
                  ? list
                  : RefreshIndicator(
                      color: SellerColors.primary,
                      onRefresh: onRefresh!,
                      child: list,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 44px white circle in the header.
class HeaderButton extends StatelessWidget {
  const HeaderButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Brand.card,
        shape: const CircleBorder(side: BorderSide(color: SellerColors.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: SvgPicture.asset(
                'assets/icons/$icon.svg',
                width: 20,
                height: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
