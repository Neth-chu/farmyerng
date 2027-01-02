import 'dart:async';

import 'package:flutter/material.dart';

import '../data/catalog_api.dart';
import '../data/models.dart';
import '../data/recent_searches.dart';
import '../theme/brand.dart';
import '../widgets/message_card.dart';
import '../widgets/page_heading.dart';
import '../widgets/product_card.dart';
import '../widgets/round_back_button.dart';
import '../widgets/search_field.dart';
import '../widgets/search_suggestions.dart';
import '../widgets/skeleton.dart';
import '../widgets/summary_card.dart';
import 'product_detail_screen.dart';

String _productCount(int n) => n == 1 ? '1 product' : '$n products';

/// Figma "Customer · Categories", "Customer · Browse" once a category is
/// opened, and "Customer · Search". The tabs hold which one in [browsing], as
/// Home opens Search too.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({
    super.key,
    this.api,
    this.active = true,
    required this.browsing,
    required this.onBrowse,
  });

  /// [browsing] when the Search page is open; no category has this id.
  static const searchPage = '#search';

  /// Injected in tests; defaults to the real backend.
  final CatalogApi? api;

  /// Whether the tab is showing; products load each time it opens.
  final bool active;

  /// The open category's id ("all" for everything), [searchPage], or null
  /// for the overview.
  final String? browsing;

  /// Opens a category or [searchPage]; null goes back.
  final ValueChanged<String?> onBrowse;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late final CatalogApi _api = widget.api ?? CatalogApi();
  final _search = TextEditingController();

  List<Category>? _categories;
  List<Product> _products = const [];
  String? _error;

  /// Only the newest request may change the page.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _search.addListener(_typed);
    if (widget.active) _load();
  }

  void _typed() => setState(() {});

  @override
  void didUpdateWidget(CategoriesScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
    // Search starts empty each time it opens.
    if (_searching && old.browsing != widget.browsing) _search.clear();
  }

  @override
  void dispose() {
    _search.dispose();
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() => _error = null);
    try {
      final (categories, products) = await (
        _api.fetchCategories(),
        _api.fetchProducts(),
      ).wait;
      if (!mounted || request != _request) return;
      setState(() {
        _categories = categories;
        _products = products;
      });
    } on ParallelWaitError catch (e) {
      if (!mounted || request != _request) return;
      final (first, second) = e.errors as (AsyncError?, AsyncError?);
      final error = (first ?? second)?.error;
      setState(
        () => _error = error is ApiException
            ? error.message
            : 'Something went wrong while loading products.',
      );
    }
  }

  bool get _searching => widget.browsing == CategoriesScreen.searchPage;

  /// Results go back to the Search page, everything else closes.
  void _back() {
    if (_searching && _search.text.isNotEmpty) {
      _search.clear();
    } else {
      widget.onBrowse(null);
    }
  }

  void _searchFor(String term) {
    FocusManager.instance.primaryFocus?.unfocus();
    RecentSearches.instance.add(term);
    _search.text = term.trim();
  }

  void _open(Product product) => ProductDetailScreen.open(
    context,
    product,
    all: _products,
    api: widget.api,
  );

  List<Product> _in(String category) => category == Category.all.id
      ? _products
      : _products.where((p) => p.category == category).toList();

  /// Products whose name, farm or category contains [query].
  List<Product> _matching(String query) {
    final labels = {
      for (final c in _categories ?? const <Category>[])
        c.id: c.label.toLowerCase(),
    };
    return _products
        .where(
          (p) =>
              p.name.toLowerCase().contains(query) ||
              p.farm.toLowerCase().contains(query) ||
              (labels[p.category] ?? '').contains(query),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final browsing = widget.browsing;
    return PopScope(
      canPop: !widget.active || browsing == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.active && browsing != null) _back();
      },
      child: ColoredBox(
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
                  // Each page starts at its top.
                  key: ValueKey(
                    _searching
                        ? 'search'
                        : browsing == null
                        ? 'all'
                        : 'browse',
                  ),
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    0,
                    13,
                    0,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: _searching
                      ? _searchPage()
                      : browsing == null
                      ? _overview()
                      : _browse(browsing),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: child,
  );

  /// What shows instead of products while they load or when they can't.
  Widget? _status() {
    if (_categories != null) return null;
    if (_error != null) {
      return MessageCard(
        emoji: '📡',
        title: 'Could not load the products',
        text: _error!,
        action: 'Try again',
        onAction: _load,
      );
    }
    // Hidden: no loading animation in the background.
    return widget.active ? const _CategoriesSkeleton() : const SizedBox();
  }

  Widget _grid(List<Product> products, {ValueChanged<Product>? onOpen}) =>
      ProductGrid(
        children: [
          for (final p in products)
            ProductCard(
              key: ValueKey(p.id),
              product: p,
              onTap: () => (onOpen ?? _open)(p),
            ),
        ],
      );

  List<Widget> _searchPage() {
    final term = _search.text.trim();
    final Widget body;
    if (term.isEmpty) {
      body = SearchSuggestions(api: _api, onSearch: _searchFor, onOpen: _open);
    } else if (_status() case final status?) {
      body = status;
    } else {
      final found = _matching(term.toLowerCase());
      final results = found.length == 1
          ? '1 result'
          : '${found.length} results';
      body = found.isEmpty
          ? MessageCard(
              emoji: '🌱',
              title: 'No results for “$term”',
              text: 'Try another product, category or farm.',
              action: 'Browse all products',
              onAction: () => widget.onBrowse(Category.all.id),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '$results for “$term”',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 18 / 13,
                    color: SellerColors.muted,
                  ),
                ),
                const SizedBox(height: 16),
                _grid(
                  found,
                  // Opening a result means the search was a good one.
                  onOpen: (p) {
                    RecentSearches.instance.add(term);
                    _open(p);
                  },
                ),
              ],
            );
    }
    return [
      _inset(_backButton()),
      const SizedBox(height: 16),
      _inset(SearchField(controller: _search, onSubmitted: _searchFor)),
      const SizedBox(height: 16),
      _inset(body),
    ];
  }

  Widget _backButton() => Align(
    alignment: Alignment.centerLeft,
    child: RoundBackButton(label: 'Back', onPressed: _back),
  );

  List<Widget> _overview() {
    final status = _status();
    final body = status != null
        ? [status]
        : [
            ProductGrid(
              runSpacing: 16,
              children: [
                for (final c in _categories!)
                  _CategoryCard(
                    category: c,
                    count: _in(c.id).length,
                    onTap: () => widget.onBrowse(c.id),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            GreenButton(
              label: 'Browse all products',
              height: 54,
              onPressed: () => widget.onBrowse(Category.all.id),
            ),
          ];
    return [
      _inset(
        const PageHeading(
          title: 'Categories',
          subtitle: 'Find fresh produce by type.',
        ),
      ),
      const SizedBox(height: 16),
      _inset(
        SearchLink(onTap: () => widget.onBrowse(CategoriesScreen.searchPage)),
      ),
      const SizedBox(height: 16),
      for (final child in body) _inset(child),
    ];
  }

  List<Widget> _browse(String id) {
    final all = id == Category.all.id;
    final categories = _categories ?? const <Category>[];
    final label = all
        ? 'All products'
        : categories.where((c) => c.id == id).firstOrNull?.label ?? 'Products';
    final status = _status();
    final products = _in(id);
    return [
      _inset(_backButton()),
      const SizedBox(height: 16),
      _inset(
        PageHeading(
          title: label,
          subtitle: status == null
              ? _productCount(products.length)
              : 'Fresh from the farm',
        ),
      ),
      const SizedBox(height: 16),
      if (status != null)
        _inset(status)
      else ...[
        _Filters(
          categories: [Category.all, ...categories],
          selected: id,
          onSelect: widget.onBrowse,
        ),
        const SizedBox(height: 16),
        _inset(
          products.isEmpty
              ? MessageCard(
                  emoji: '🌱',
                  title: 'Nothing here yet',
                  text: 'No farmer is selling this right now.',
                  action: all ? null : 'Browse all products',
                  onAction: () => widget.onBrowse(Category.all.id),
                )
              : _grid(products),
        ),
      ],
    ];
  }
}

/// A category's picture, name and how many products are for sale in it.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.count,
    required this.onTap,
  });

  final Category category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Vegetables and fruits have a coloured tile, the rest an outlined one.
    final tint = switch (category.id) {
      'vegetables' => SellerColors.softGreen,
      'fruits' => SellerColors.softOrange,
      _ => null,
    };
    return Semantics(
      button: true,
      label: '${category.label}, ${_productCount(count)}',
      excludeSemantics: true,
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
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tint ?? Brand.card,
                    borderRadius: BorderRadius.circular(16),
                    border: tint == null
                        ? Border.all(color: SellerColors.border)
                        : null,
                  ),
                  child: Text(
                    category.emoji,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(fontSize: 42),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 22 / 16,
                    fontWeight: FontWeight.w600,
                    color: SellerColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _productCount(count),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 18 / 13,
                    color: SellerColors.muted,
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

/// Figma "Category filters": choice chips in one sideways-scrolling row,
/// starting where the open category can be seen.
class _Filters extends StatefulWidget {
  const _Filters({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  final List<Category> categories;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  final _scroll = ScrollController();
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _selectedKey.currentContext?.findRenderObject();
      if (chip == null || !_scroll.hasClients) return;
      _scroll.position.ensureVisible(chip, alignment: 0.5);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (final (i, c) in widget.categories.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            _Chip(
              key: c.id == widget.selected ? _selectedKey : null,
              label: c.label,
              selected: c.id == widget.selected,
              onTap: () => widget.onSelect(c.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? SellerColors.softGreen : Brand.card,
        clipBehavior: Clip.antiAlias,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? SellerColors.primary : SellerColors.border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                height: 20 / 14,
                fontWeight: FontWeight.w600,
                color: selected ? SellerColors.greenText : SellerColors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoriesSkeleton extends StatelessWidget {
  const _CategoriesSkeleton();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      label: 'Loading categories',
      child: ProductGrid(
        runSpacing: 16,
        children: [
          for (var i = 0; i < 4; i++)
            const SkeletonCard(
              radius: 17,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bone(width: 64, height: 64, radius: 16),
                  SizedBox(height: 12),
                  SkeletonLines([0.7, 0.5]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
