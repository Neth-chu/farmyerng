import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/favorites.dart';
import '../data/models.dart';
import '../theme/brand.dart';

/// White circle with a heart that saves [product] (Figma "Saved to
/// favorites"): green when saved, grey when not.
class FavoriteButton extends StatefulWidget {
  const FavoriteButton({
    super.key,
    required this.product,
    this.size = 41,
    this.outlined = true,
  });

  final Product product;
  final double size;
  final bool outlined;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  final _favorites = FavoritesStore.instance;

  @override
  void initState() {
    super.initState();
    _favorites.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _favorites,
      builder: (context, _) {
        final saved = _favorites.contains(widget.product.id);
        return Semantics(
          button: true,
          toggled: saved,
          label: 'Save ${widget.product.name} to favorites',
          excludeSemantics: true,
          child: Material(
            color: Brand.card,
            shape: CircleBorder(
              side: widget.outlined
                  ? const BorderSide(color: SellerColors.border)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _favorites.toggle(widget.product.id),
              child: SizedBox.square(
                dimension: widget.size,
                child: Center(
                  child: SvgPicture.asset(
                    'assets/icons/product_heart.svg',
                    width: 19,
                    height: 19,
                    colorFilter: saved
                        ? null
                        : const ColorFilter.mode(
                            SellerColors.neutral,
                            BlendMode.srcIn,
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
