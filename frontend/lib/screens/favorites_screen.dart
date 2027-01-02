import 'package:flutter/material.dart';

import '../data/catalog_api.dart';
import '../data/favorites.dart';
import '../data/models.dart';
import '../theme/brand.dart';
import '../widgets/message_card.dart';
import '../widgets/page_heading.dart';
import '../widgets/product_card.dart';
import '../widgets/skeleton.dart';
import 'product_detail_screen.dart';

/// Figma "Favorite": the products the customer saved with the heart, with
/// today's prices.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, this.api, this.active = true, this.onShop});

  /// Injected in tests; defaults to the real backend.
  final CatalogApi? api;

  /// Whether the page is showing; products load each time it opens.
  final bool active;

  /// Opens the shop from the empty list.
  final VoidCallback? onShop;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late final CatalogApi _api = widget.api ?? CatalogApi();
  final _favorites = FavoritesStore.instance;

  List<Product>? _products;
  String? _error;

  /// Only the newest request may change the page.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _favorites.addListener(_changed);
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(FavoritesScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  @override
  void dispose() {
    _favorites.removeListener(_changed);
    if (widget.api == null) _api.close();
    super.dispose();
  }

  /// Removing a heart hides the card right away; a heart added from a
  /// product opened here needs its product read.
  void _changed() {
    if (!mounted || !widget.active) return;
    setState(() {});
    final known = _products?.map((p) => p.id).toSet();
    if (known != null && !known.containsAll(_favorites.ids)) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    await _favorites.load();
    if (!mounted || request != _request) return;
    setState(() => _error = null);
    try {
      final products = await _api.fetchProductsById(_favorites.ids);
      if (mounted && request == _request) setState(() => _products = products);
    } on ApiException catch (e) {
      if (mounted && request == _request) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = _products?.where((p) => _favorites.contains(p.id)).toList();
    final List<Widget> body;
    if (_error != null && (saved == null || saved.isEmpty)) {
      body = [
        MessageCard(
          emoji: '📡',
          title: 'Could not load your favorites',
          text: _error!,
          action: 'Try again',
          onAction: _load,
        ),
      ];
    } else if (saved == null && !widget.active) {
      // Hidden: no loading animation in the background.
      body = const [];
    } else if (saved == null) {
      body = const [_FavoritesSkeleton()];
    } else if (saved.isEmpty) {
      body = [
        MessageCard(
          emoji: '💚',
          title: 'No favorites yet',
          text: 'Tap the heart on a product to save it here.',
          action: widget.onShop == null ? null : 'Browse fresh picks',
          onAction: widget.onShop,
        ),
      ];
    } else {
      body = [
        ItemsHeading(title: 'Saved produce', count: saved.length),
        const SizedBox(height: 13),
        ProductGrid(
          children: [
            for (final p in saved)
              ProductCard(
                key: ValueKey(p.id),
                product: p,
                onTap: () => ProductDetailScreen.open(
                  context,
                  p,
                  all: saved,
                  api: widget.api,
                ),
              ),
          ],
        ),
        const SizedBox(height: 35),
        const Divider(height: 1, thickness: 1, color: Brand.divider),
        const SizedBox(height: 11),
        const Text(
          'Tap a heart in the market to save produce here.',
          style: TextStyle(
            fontSize: 13,
            height: 18 / 13,
            color: SellerColors.muted,
          ),
        ),
      ];
    }

    return ColoredBox(
      color: Brand.cream,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              color: SellerColors.primary,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  20,
                  13,
                  20,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  const PageHeading(
                    title: 'Favorite',
                    subtitle: 'Your saved produce, all in one place.',
                    icon: 'favorite_badge',
                  ),
                  const SizedBox(height: 23),
                  ...body,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoritesSkeleton extends StatelessWidget {
  const _FavoritesSkeleton();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      label: 'Loading your favorites',
      child: ProductGrid(
        children: [for (var i = 0; i < 4; i++) const ProductCardSkeleton()],
      ),
    );
  }
}
