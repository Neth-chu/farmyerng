import 'package:flutter/material.dart';

import '../data/auth_session.dart';
import '../data/cart.dart';
import '../data/catalog_api.dart';
import '../data/models.dart';
import '../theme/brand.dart';
import '../widgets/cart_confirmation.dart';
import '../widgets/skeleton.dart';
import '../widgets/user_avatar.dart';
import 'product_detail_screen.dart';

const _hPad = 20.0;

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.api,
    this.onOpenAccount,
    this.active = true,
  });

  final bool active;

  /// Injected in tests; defaults to the real backend.
  final CatalogApi? api;

  /// Tapping the profile picture opens the Account tab.
  final VoidCallback? onOpenAccount;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final CatalogApi _api = widget.api ?? CatalogApi();
  late Future<Catalog> _future = _api.fetchCatalog();

  String _category = Category.all.id;
  String _query = '';
  Future<void>? _refreshing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.api == null) _api.close();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _reload();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.active) _reload();
  }

  Future<void> _reload() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    final next = _api.fetchCatalog();
    setState(() {
      _future = next;
    });
    try {
      final catalog = await next;
      if (mounted &&
          _category != 'all' &&
          !catalog.categories.any((c) => c.id == _category)) {
        setState(() => _category = Category.all.id);
      }
    } catch (_) {
      // Shown by the FutureBuilder.
    }
  }

  List<Product> _filter(List<Product> all) {
    final q = _query.trim().toLowerCase();
    return all
        .where(
          (p) =>
              (_category == 'all' || p.category == _category) &&
              (q.isEmpty ||
                  p.name.toLowerCase().contains(q) ||
                  p.farm.toLowerCase().contains(q)),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Brand.cream,
      child: SafeArea(
        bottom: false,
        child: FutureBuilder<Catalog>(
          future: _future,
          builder: (context, snapshot) {
            final catalog = snapshot.data;
            final loading =
                snapshot.connectionState != ConnectionState.done &&
                catalog == null;
            return RefreshIndicator(
              color: Brand.green,
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  top: 8,
                  bottom: 24 + MediaQuery.paddingOf(context).bottom,
                ),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  _Header(onOpenAccount: widget.onOpenAccount),
                  _SearchBox(onChanged: (v) => setState(() => _query = v)),
                  const _SeasonBanner(),
                  if (loading)
                    const _LoadingState()
                  else if (catalog == null)
                    _ErrorState(error: snapshot.error, onRetry: _reload)
                  else
                    ..._catalogSections(catalog),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _catalogSections(Catalog catalog) {
    final categories = [Category.all, ...catalog.categories];
    final products = _filter(catalog.products);
    final farmers = catalog.farmers.take(5).toList();
    return [
      const _SectionHeader(title: 'Categories'),
      SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: _hPad),
          itemCount: categories.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final c = categories[i];
            return _CategoryChip(
              category: c,
              active: c.id == _category,
              onTap: () => setState(() => _category = c.id),
            );
          },
        ),
      ),
      const _SectionHeader(title: 'Fresh today', action: 'See all'),
      if (products.isEmpty)
        const _EmptyState()
      else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _hPad),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = constraints.maxWidth * 0.48;
              return Wrap(
                spacing: constraints.maxWidth * 0.04,
                runSpacing: 14,
                children: [
                  for (final p in products)
                    SizedBox(
                      width: cardWidth,
                      child: _ProductCard(
                        product: p,
                        onTap: () => ProductDetailScreen.open(
                          context,
                          p,
                          all: catalog.products,
                          api: _api,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      const _SectionHeader(title: 'Farmers near you', action: 'See all'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: _hPad),
        child: Column(
          children: [
            for (final f in farmers)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _FarmerRow(farmer: f),
              ),
          ],
        ),
      ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({this.onOpenAccount});

  final VoidCallback? onOpenAccount;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthSession.instance,
      builder: (context, _) {
        final user = AuthSession.instance.user;
        final firstName = user?.name.trim().split(RegExp(r'\s+')).first ?? '';
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: _hPad),
          child: Row(
            children: [
              InkWell(
                onTap: onOpenAccount,
                customBorder: const CircleBorder(),
                child: user == null
                    ? ClipOval(
                        child: Container(
                          width: 48,
                          height: 48,
                          color: Colors.white,
                          child: Image.asset('assets/images/logo.png'),
                        ),
                      )
                    : UserAvatar(user: user),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      firstName.isEmpty ? 'Hello 👋' : 'Hello, $firstName 👋',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Brand.textMuted,
                      ),
                    ),
                    const Text(
                      "What's fresh today?",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Brand.text,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Material(
                color: Brand.greenSoft,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Cart',
                  onPressed: () {},
                  icon: const Icon(
                    Icons.shopping_basket_outlined,
                    size: 22,
                    color: Brand.green,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 18, _hPad, 0),
      child: TextField(
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontSize: 16, color: Brand.text),
        decoration: InputDecoration(
          hintText: 'Search vegetables, fruits, farms…',
          hintStyle: const TextStyle(color: Brand.textMuted),
          prefixIcon: const Icon(
            Icons.search,
            size: 20,
            color: Brand.textMuted,
          ),
          filled: true,
          fillColor: Brand.card,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Brand.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Brand.green),
          ),
        ),
      ),
    );
  }
}

class _SeasonBanner extends StatelessWidget {
  const _SeasonBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(_hPad, 18, _hPad, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Brand.green,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MANGO SEASON',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: Brand.goldSoft,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Straight from the farm, picked this morning',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 24 / 18,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {},
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.gold,
                    foregroundColor: const Color(0xFF3A2A05),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Shop now'),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Text('🥭', style: TextStyle(fontSize: 72)),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action});

  final String title;
  final String? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 26, _hPad, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Brand.text,
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (action != null)
            GestureDetector(
              onTap: () {},
              child: Text(
                action!,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Brand.green,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.active,
    required this.onTap,
  });

  final Category category;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      child: Material(
        color: active ? Brand.green : Brand.card,
        shape: StadiumBorder(
          side: BorderSide(color: active ? Brand.green : Brand.border),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Text(category.emoji, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 6),
                Text(
                  category.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: active ? Colors.white : Brand.text,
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

/// The gold + on a product card: puts one unit in the cart.
class _AddToCart extends StatelessWidget {
  const _AddToCart({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add ${product.name} to cart',
      excludeSemantics: true,
      child: Material(
        color: Brand.gold,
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
            child: Icon(Icons.add, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Brand.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Brand.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 110,
              color: product.tint,
              child: Stack(
                children: [
                  if (product.photo != null && product.photo!.isNotEmpty)
                    Positioned.fill(
                      child: Image.network(
                        product.photo!,
                        fit: BoxFit.cover,
                        cacheWidth: 600,
                        loadingBuilder: skeletonImage,
                        errorBuilder: (_, _, _) => Center(
                          child: Text(
                            product.emoji,
                            style: const TextStyle(fontSize: 54),
                          ),
                        ),
                      ),
                    )
                  else
                    Center(
                      child: Text(
                        product.emoji,
                        style: const TextStyle(fontSize: 54),
                      ),
                    ),
                  if (product.distanceKm != null)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${product.distanceKm!.toStringAsFixed(1)} km',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Brand.textMuted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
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
                      color: Brand.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    product.farm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Brand.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: '\$${product.price.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Brand.green,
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
                      _AddToCart(product: product),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Text('🌱', style: TextStyle(fontSize: 36)),
          SizedBox(height: 6),
          Text(
            'Nothing found. Try another search or category.',
            style: TextStyle(color: Brand.textMuted, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _FarmerRow extends StatelessWidget {
  const _FarmerRow({required this.farmer});

  final Farmer farmer;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Brand.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Brand.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Brand.goldSoft,
                  shape: BoxShape.circle,
                ),
                child: Text(farmer.emoji, style: const TextStyle(fontSize: 26)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      farmer.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Brand.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${farmer.specialty} · ${farmer.province}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Brand.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Brand.greenSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '★ ${farmer.rating.toStringAsFixed(1)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Brand.greenDark,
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

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(title: 'Categories'),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: _hPad),
              itemCount: 5,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, _) => const Bone(width: 96, radius: 20),
            ),
          ),
          const _SectionHeader(title: 'Fresh today'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _hPad),
            child: LayoutBuilder(
              builder: (context, constraints) => Wrap(
                spacing: constraints.maxWidth * 0.04,
                runSpacing: 14,
                children: [
                  for (var i = 0; i < 4; i++)
                    SizedBox(
                      width: constraints.maxWidth * 0.48,
                      child: const _ProductCardSkeleton(),
                    ),
                ],
              ),
            ),
          ),
          const _SectionHeader(title: 'Farmers near you'),
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.fromLTRB(_hPad, 0, _hPad, 10),
              child: SkeletonCard(
                padding: EdgeInsets.all(12),
                child: Row(
                  children: [
                    Bone.circle(48),
                    SizedBox(width: 12),
                    Expanded(child: SkeletonLines([0.5, 0.75])),
                    SizedBox(width: 12),
                    Bone(width: 52, height: 26, radius: 13),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProductCardSkeleton extends StatelessWidget {
  const _ProductCardSkeleton();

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

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message = error is ApiException
        ? error.toString()
        : 'Something went wrong while loading products.';
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 40, _hPad, 0),
      child: Column(
        children: [
          const Text('📡', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Brand.textMuted, fontSize: 14),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onRetry,
            style: FilledButton.styleFrom(backgroundColor: Brand.green),
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
