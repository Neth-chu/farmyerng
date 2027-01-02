import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/brand.dart';

/// The big title, a line under it and an optional round icon (Figma "Title
/// and cart icon"), on Cart, Favorite and Profile.
class PageHeading extends StatelessWidget {
  const PageHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon,
  });

  final String title;
  final String subtitle;

  /// Name of a 23px icon in assets/icons.
  final String? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 35,
                  height: 42 / 35,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.2,
                  color: SellerColors.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 15,
                  height: 22 / 15,
                  color: SellerColors.muted,
                ),
              ),
            ],
          ),
        ),
        if (icon != null) ...[
          const SizedBox(width: 12),
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: CustomerNavColors.selected,
              shape: BoxShape.circle,
            ),
            child: SvgPicture.asset('assets/icons/$icon.svg'),
          ),
        ],
      ],
    );
  }
}

/// A section title with an "N items" pill (Figma "Cart items heading").
class ItemsHeading extends StatelessWidget {
  const ItemsHeading({super.key, required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              height: 26 / 20,
              fontWeight: FontWeight.w700,
              color: SellerColors.text,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: CustomerNavColors.selected,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            count == 1 ? '1 item' : '$count items',
            style: const TextStyle(
              fontSize: 12,
              height: 16 / 12,
              fontWeight: FontWeight.w600,
              color: SellerColors.greenText,
            ),
          ),
        ),
      ],
    );
  }
}
