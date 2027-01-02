import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/catalog_api.dart';
import '../data/models.dart';
import '../theme/brand.dart';
import '../widgets/auth/auth_controls.dart';
import '../widgets/product_card.dart';
import '../widgets/search_field.dart';
import '../widgets/skeleton.dart';
import 'notifications_screen.dart';
import 'product_detail_screen.dart';

const _hPad = 20.0;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.api, this.active = true, this.onSearch});

  final bool active;

  /// Injected in tests; defaults to the real backend.
  final CatalogApi? api;

  /// Opens the Search page.
  final VoidCallback? onSearch;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final CatalogApi _api = widget.api ?? CatalogApi();
  late Future<Catalog> _future = _api.fetchCatalog();

  String _category = Category.all.id;
  bool _allFarmers = false;

  final _productsKey = GlobalKey();
  final _farmersKey = GlobalKey();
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

  void _scrollTo(GlobalKey section) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = section.currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: MediaQuery.disableAnimationsOf(target)
            ? Duration.zero
            : const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    });
  }

  /// Shows one category (or everything), from the banner and "See all".
  void _browse(String category) {
    setState(() => _category = category);
    _scrollTo(_productsKey);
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
              // Not lazy, so "Discover shops" can scroll to the farms below.
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  bottom: 24 + MediaQuery.paddingOf(context).bottom,
                ),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Header(),
                    _SearchRow(onSearch: widget.onSearch),
                    _SeasonBanner(
                      onTap: () => _browse(
                        catalog?.categories
                                .where((c) => c.id.startsWith('fruit'))
                                .firstOrNull
                                ?.id ??
                            Category.all.id,
                      ),
                    ),
                    if (loading)
                      const _LoadingState()
                    else if (catalog == null)
                      _ErrorState(error: snapshot.error, onRetry: _reload)
                    else
                      ..._catalogSections(catalog),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _catalogSections(Catalog catalog) {
    final categories = [Category.all, ...catalog.categories];
    final products = _category == Category.all.id
        ? catalog.products
        : catalog.products.where((p) => p.category == _category).toList();
    final farmers = _allFarmers
        ? catalog.farmers
        : catalog.farmers.take(5).toList();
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
      if (farmers.isNotEmpty)
        _DiscoverShops(onTap: () => _scrollTo(_farmersKey)),
      _SectionHeader(
        key: _productsKey,
        title: 'Fresh today',
        top: farmers.isNotEmpty ? 14 : 25,
        onSeeAll: () => _browse(Category.all.id),
      ),
      if (products.isEmpty)
        const _EmptyState()
      else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _hPad),
          child: ProductGrid(
            children: [
              for (final p in products)
                ProductCard(
                  product: p,
                  pictureHeight: 111,
                  showHeart: false,
                  onTap: () => ProductDetailScreen.open(
                    context,
                    p,
                    all: catalog.products,
                    api: _api,
                  ),
                ),
            ],
          ),
        ),
      if (farmers.isNotEmpty) ...[
        _SectionHeader(
          key: _farmersKey,
          title: 'Farmers near you',
          onSeeAll: catalog.farmers.length > farmers.length
              ? () => setState(() => _allFarmers = true)
              : null,
        ),
        for (final f in farmers)
          Padding(
            padding: const EdgeInsets.fromLTRB(_hPad, 0, _hPad, 10),
            child: _FarmerRow(farmer: f),
          ),
      ],
    ];
  }
}

/// Figma "Market header": the crest and a greeting.
class _Header extends StatelessWidget {
  const _Header();

  static String get _greeting => switch (DateTime.now().hour) {
    >= 5 && < 12 => 'Good morning',
    >= 12 && < 17 => 'Good afternoon',
    _ => 'Good evening',
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 1, _hPad, 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Row(
          children: [
            Image.asset('assets/images/home/crest.png', width: 48, height: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _greeting,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 19 / 14,
                            color: Brand.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Image.asset(
                        'assets/images/home/wave.png',
                        width: 20.5,
                        height: 19.6,
                      ),
                    ],
                  ),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "What's fresh today?",
                      style: TextStyle(
                        fontSize: 21.3,
                        height: 25 / 21.3,
                        fontWeight: FontWeight.w800,
                        color: SellerColors.text,
                      ),
                    ),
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

/// Figma "Search": the search field, messages and notifications.
class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.onSearch});

  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    Widget round(String icon, String label, VoidCallback onTap) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SvgPicture.asset('assets/icons/$icon.svg'),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _hPad),
      child: Row(
        children: [
          Expanded(
            child: SearchLink(
              hint: 'Search products, farms',
              icon: 'home_search',
              gap: 12,
              radius: 14,
              fontSize: 16,
              onTap: onSearch,
            ),
          ),
          const SizedBox(width: 8),
          round(
            'home_messages',
            'Messages',
            () => showComingSoon(context, 'Chat with farmers'),
          ),
          const SizedBox(width: 8),
          round(
            'home_notifications',
            'Notifications',
            () => NotificationsScreen.open(context),
          ),
        ],
      ),
    );
  }
}

/// Figma "Mango season banner"; tapping it shows the fruits.
class _SeasonBanner extends StatelessWidget {
  const _SeasonBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 18, _hPad, 0),
      child: Material(
        color: SellerColors.secondary,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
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
                          height: 16 / 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.6,
                          color: HomeColors.bannerLabel,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Straight from the farm,\npicked this morning',
                        style: TextStyle(
                          fontSize: 18,
                          height: 24 / 18,
                          fontWeight: FontWeight.w700,
                          color: Brand.card,
                        ),
                      ),
                      const SizedBox(height: 11),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: SellerColors.accent,
                          borderRadius: BorderRadius.circular(17),
                        ),
                        child: const Text(
                          'Shop now',
                          style: TextStyle(
                            fontSize: 14,
                            height: 17 / 14,
                            fontWeight: FontWeight.w700,
                            color: SellerColors.orangeText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Image.asset(
                  'assets/images/home/mango.png',
                  width: 68.28,
                  height: 75.1,
                ),
                const SizedBox(width: 4.7),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma "Discover shops": jumps to the farms further down.
class _DiscoverShops extends StatelessWidget {
  const _DiscoverShops({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 25, _hPad, 0),
      child: Material(
        color: Brand.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(17),
          side: const BorderSide(color: SellerColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: SellerColors.softGreen,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SvgPicture.asset('assets/icons/seller_store.svg'),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Discover shops',
                        style: TextStyle(
                          fontSize: 14,
                          height: 20 / 14,
                          fontWeight: FontWeight.w600,
                          color: SellerColors.text,
                        ),
                      ),
                      SizedBox(height: 1),
                      Text(
                        'Local farms, open times and reviews',
                        style: TextStyle(
                          fontSize: 12,
                          height: 16 / 12,
                          fontWeight: FontWeight.w600,
                          color: SellerColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SvgPicture.asset('assets/icons/seller_chevron.svg'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    super.key,
    required this.title,
    this.top = 25,
    this.onSeeAll,
  });

  final String title;

  /// Space above the title.
  final double top;

  /// Shows "See all" when set.
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(_hPad, top, _hPad, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 19,
                height: 24 / 19,
                fontWeight: FontWeight.w800,
                color: SellerColors.text,
              ),
            ),
          ),
          if (onSeeAll != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSeeAll,
              child: const Padding(
                padding: EdgeInsets.only(left: 12),
                child: Text(
                  'See all',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: SellerColors.secondary,
                  ),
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
        color: active ? SellerColors.secondary : Brand.card,
        shape: StadiumBorder(
          side: BorderSide(
            color: active ? SellerColors.secondary : SellerColors.border,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Text(category.emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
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
            'Nothing here yet. Try another category.',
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
    // New farms have no specialty, province or rating yet.
    final about = [
      farmer.specialty,
      farmer.province,
    ].where((s) => s.isNotEmpty).join(' · ');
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
                    if (about.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        about,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Brand.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (farmer.rating > 0)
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
            child: ProductGrid(
              children: [
                for (var i = 0; i < 4; i++) const ProductCardSkeleton(),
              ],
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
