import 'package:flutter/material.dart';

import '../data/cart.dart';
import '../data/models.dart';
import '../theme/brand.dart';
import 'cart_confirmation.dart';
import 'favorite_button.dart';
import 'skeleton.dart';
import 'summary_card.dart';

/// The farmer's photo of [product], or its emoji when there is none.
class ProductPicture extends StatelessWidget {
  const ProductPicture({super.key, required this.product, this.emojiSize = 54});

  final Product product;
  final double emojiSize;

  @override
  Widget build(BuildContext context) {
    final emoji = Center(
      child: Text(product.emoji, style: TextStyle(fontSize: emojiSize)),
    );
    final url = product.photo;
    if (url == null || url.isEmpty) return emoji;
    return Image.network(
      url,
      fit: BoxFit.cover,
      cacheWidth: 600,
      loadingBuilder: skeletonImage,
      errorBuilder: (_, _, _) => emoji,
    );
  }
}

/// Product cards two to a row, 14 apart (Figma "Product grid").
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.children, this.runSpacing = 14});

  final List<Widget> children;
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = ((constraints.maxWidth - 14) / 2).floorToDouble();
        return Wrap(
          spacing: 14,
          runSpacing: runSpacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

/// A product in a grid: picture, distance, name, farm, price and the gold +
/// that puts one unit in the cart.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.pictureHeight = 126,
    this.showHeart = true,
  });

  final Product product;
  final VoidCallback onTap;

  /// 126 on Favorite and "You may also like", 111 on Home.
  final double pictureHeight;

  /// Whether the heart that saves the product shows on the picture.
  final bool showHeart;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Brand.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: SellerColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: pictureHeight,
              color: product.tint,
              child: Stack(
                children: [
                  Positioned.fill(child: ProductPicture(product: product)),
                  if (product.distanceKm case final km?)
                    Positioned(
                      top: 9,
                      left: 9,
                      child: Container(
                        height: 19,
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${km.toStringAsFixed(1)} km',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Brand.textMuted,
                          ),
                        ),
                      ),
                    ),
                  if (showHeart)
                    Positioned(
                      top: 9,
                      right: 9,
                      child: FavoriteButton(
                        product: product,
                        size: 32,
                        outlined: false,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: SellerColors.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    product.farm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Brand.textMuted,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: dollars(product.price),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: SellerColors.secondary,
                            ),
                            children: [
                              TextSpan(
                                text: ' / ${product.unit}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Brand.textMuted,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: 'Add ${product.name} to cart',
                        excludeSemantics: true,
                        child: Material(
                          color: SellerColors.accent,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              CartStore.instance.add(product);
                              showCartConfirmation(
                                context,
                                message: '${product.name} added to your cart.',
                              );
                            },
                            child: const SizedBox.square(
                              dimension: 30,
                              child: Center(
                                child: Text(
                                  '+',
                                  style: TextStyle(
                                    fontSize: 21,
                                    height: 1.21,
                                    fontWeight: FontWeight.w700,
                                    color: Brand.onGold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A [ProductCard] while products load.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const SkeletonCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Bone(height: 110, radius: 0),
          Padding(
            padding: EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SkeletonLines([0.75, 0.5]),
                SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: SkeletonLines([0.7], height: 16)),
                    Bone.circle(30),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
