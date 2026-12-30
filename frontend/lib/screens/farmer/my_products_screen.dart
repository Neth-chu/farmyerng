import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../data/auth_session.dart';
import '../../data/farmer_api.dart';
import '../../data/models.dart';
import '../../theme/brand.dart';
import '../../widgets/seller/seller_form.dart';
import '../../widgets/skeleton.dart';
import 'edit_product_screen.dart';
import 'product_preview_screen.dart';
import 'upload_product_screen.dart';

enum ProductSort {
  newest('Newest'),
  price('Price');

  const ProductSort(this.label);
  final String label;
}

/// Figma "04 My products": every listing of the farm, with search, status
/// chips, the "Filter products" sheet and a per-product actions sheet.
class MyProductsScreen extends StatefulWidget {
  const MyProductsScreen({super.key});

  @override
  State<MyProductsScreen> createState() => _MyProductsScreenState();
}

class _MyProductsScreenState extends State<MyProductsScreen> {
  final _search = TextEditingController();
  List<FarmerProduct>? _products;
  List<Category> _categories = const [];
  String? _error;
  ProductState? _status;
  String? _category;
  ProductSort _sort = ProductSort.newest;

  @override
  void initState() {
    super.initState();
    FarmerApi.productsChanged.addListener(_load);
    _load();
    _loadCategories();
  }

  @override
  void dispose() {
    FarmerApi.productsChanged.removeListener(_load);
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = AuthSession.instance.token;
    if (token == null) {
      setState(() => _error = 'Please sign in again.');
      return;
    }
    try {
      final list = await FarmerApi.instance.products(token);
      if (!mounted) return;
      setState(() {
        _products = list;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    }
  }

  Future<void> _loadCategories() async {
    try {
      final list = await UploadProductScreen.catalog().fetchCategories();
      if (mounted) setState(() => _categories = list);
    } catch (_) {
      // The filter sheet then offers only "All".
    }
  }

  List<FarmerProduct> get _shown {
    final query = _search.text.trim().toLowerCase();
    final list = [
      for (final p in _products ?? const <FarmerProduct>[])
        if ((_status == null || p.state == _status) &&
            (_category == null || p.category == _category) &&
            (query.isEmpty ||
                p.name.toLowerCase().contains(query) ||
                p.variety.toLowerCase().contains(query)))
          p,
    ];
    if (_sort == ProductSort.price) {
      list.sort(
        (a, b) =>
            (a.price ?? double.infinity).compareTo(b.price ?? double.infinity),
      );
    }
    return list;
  }

  String? _categoryLabel(String? slug) {
    for (final c in _categories) {
      if (c.id == slug) return c.label;
    }
    return null;
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<_Filters>(
      context: context,
      backgroundColor: SellerColors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _FilterSheet(
        categories: _categories,
        initial: _Filters(_category, _status, _sort),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _category = result.category;
      _status = result.status;
      _sort = result.sort;
    });
  }

  Future<void> _chooseSort() async {
    final value = await showSellerOptions(
      context,
      title: 'Sort by',
      options: [for (final s in ProductSort.values) (s.name, s.label)],
      selected: _sort.name,
    );
    if (value == null || !mounted) return;
    setState(() => _sort = ProductSort.values.byName(value));
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Sends [changes] for [product]; shows what went wrong on failure.
  Future<bool> _update(
    FarmerProduct product,
    Map<String, Object> changes,
    String done,
  ) async {
    final token = AuthSession.instance.token;
    if (token == null) return false;
    try {
      await FarmerApi.instance.updateProduct(token, product.id, changes);
      if (mounted) _toast(done);
      return true;
    } on FormApiException catch (e) {
      if (mounted) _toast(e.fieldErrors.values.firstOrNull ?? e.message);
    } catch (e) {
      if (mounted) _toast('$e');
    }
    return false;
  }

  Future<void> _openActions(FarmerProduct product) async {
    final action = await showModalBottomSheet<_Action>(
      context: context,
      backgroundColor: SellerColors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ActionsSheet(product: product),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _Action.view:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ProductPreviewScreen.saved(
              listing: product,
              categoryLabel: _categoryLabel(product.category),
              farmName: FarmerApi.instance.lastDashboard?.farmName ?? '',
            ),
          ),
        );
      case _Action.edit:
        await EditProductScreen.open(context, product);
      case _Action.stock:
        final unit = product.stockUnit ?? product.unit ?? '';
        final value = await _askNumber(
          title: 'Update stock',
          label: 'Stock quantity',
          initial: product.stockQuantity,
          suffix: unit,
          allowZero: true,
        );
        if (value != null) {
          await _update(product, {
            'stock_quantity': value,
          }, '${product.name}: ${formatQuantity(value)} $unit in stock.');
        }
      case _Action.price:
        final value = await _askNumber(
          title: 'Change price',
          label: 'Price per ${product.unit ?? 'unit'}',
          initial: product.price,
          prefix: r'$',
        );
        if (value != null) {
          await _update(
            product,
            {'price': value},
            '${product.name} now costs ${formatDollars(value, cents: true)}.',
          );
        }
      case _Action.pause:
        await _update(product, {
          'status': 'paused',
        }, '${product.name} is hidden from customers.');
      case _Action.publish:
        await _update(product, {
          'status': 'published',
        }, '${product.name} is now for sale.');
      case _Action.delete:
        await _confirmDelete(product);
    }
  }

  Future<double?> _askNumber({
    required String title,
    required String label,
    double? initial,
    String? prefix,
    String? suffix,
    bool allowZero = false,
  }) {
    return showModalBottomSheet<double>(
      context: context,
      backgroundColor: SellerColors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _NumberSheet(
        title: title,
        label: label,
        initial: initial,
        prefix: prefix,
        suffix: suffix,
        allowZero: allowZero,
      ),
    );
  }

  Future<void> _confirmDelete(FarmerProduct product) async {
    if (!await confirmProductDelete(context, product.name) || !mounted) {
      return;
    }
    final token = AuthSession.instance.token;
    if (token == null) return;
    try {
      await FarmerApi.instance.deleteProduct(token, product.id);
      if (mounted) _toast('${product.name} was deleted.');
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = _products;
    final shown = _shown;
    return ColoredBox(
      color: SellerColors.surface,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                _TopBar(onAdd: () => UploadProductScreen.open(context)),
                Expanded(
                  child: products == null
                      ? _error == null
                            ? const _ProductsSkeleton()
                            : Center(
                                child: _Message(
                                  title: 'Could not load your products',
                                  body: _error!,
                                  action: 'Try again',
                                  onAction: () {
                                    setState(() => _error = null);
                                    _load();
                                  },
                                ),
                              )
                      : RefreshIndicator(
                          color: SellerColors.primary,
                          onRefresh: _load,
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                            children: [
                              _SearchRow(
                                controller: _search,
                                onChanged: (_) => setState(() {}),
                                onFilter: _openFilters,
                                filtered:
                                    _category != null ||
                                    _sort != ProductSort.newest,
                              ),
                              const SizedBox(height: 16),
                              _StatusChips(
                                selected: _status,
                                onSelected: (s) => setState(() => _status = s),
                              ),
                              const SizedBox(height: 16),
                              _CountRow(
                                count: shown.length,
                                sort: _sort,
                                onSort: _chooseSort,
                              ),
                              const SizedBox(height: 16),
                              if (products.isEmpty)
                                _Message(
                                  title: 'No products yet',
                                  body:
                                      'Add your first product so customers '
                                      'can find it.',
                                  action: 'Add product',
                                  onAction: () =>
                                      UploadProductScreen.open(context),
                                )
                              else if (shown.isEmpty)
                                const _Message(
                                  title: 'No matching products',
                                  body: 'Try another search or filter.',
                                )
                              else
                                for (final p in shown) ...[
                                  _ProductCard(
                                    product: p,
                                    onEdit: () =>
                                        EditProductScreen.open(context, p),
                                    onMore: () => _openActions(p),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                            ],
                          ),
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

/// "120", "2.5", "0.25".
String formatQuantity(double value) {
  if (value == value.roundToDouble()) return '${value.round()}';
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          const Expanded(child: Text('My products', style: SellerText.title)),
          _IconBox(
            icon: 'seller_plus',
            label: 'Add product',
            size: 44,
            radius: 12,
            onTap: onAdd,
          ),
        ],
      ),
    );
  }
}

/// The search row, filters and product cards, while they load.
class _ProductsSkeleton extends StatelessWidget {
  const _ProductsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      label: 'Loading your products',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          const Row(
            children: [
              Expanded(child: Bone(height: 52, radius: 14)),
              SizedBox(width: 10),
              Bone(width: 52, height: 52, radius: 14),
            ],
          ),
          const SizedBox(height: 16),
          const Row(
            children: [
              Bone(width: 52, height: 40, radius: 20),
              SizedBox(width: 8),
              Bone(width: 80, height: 40, radius: 20),
              SizedBox(width: 8),
              Bone(width: 96, height: 40, radius: 20),
            ],
          ),
          const SizedBox(height: 16),
          const SkeletonLines([0.35]),
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: SkeletonCard(
                padding: EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Bone(width: 96, height: 96, radius: 12),
                        SizedBox(width: 12),
                        Expanded(child: SkeletonLines([0.4, 0.8, 0.55, 0.45])),
                      ],
                    ),
                    SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: SkeletonLines([0.8])),
                        Bone(width: 44, height: 44, radius: 12),
                        SizedBox(width: 8),
                        Bone(width: 44, height: 44, radius: 12),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// White square button with a border and a centred icon.
class _IconBox extends StatelessWidget {
  const _IconBox({
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 44,
    this.radius = 12,
    this.iconSize = 20,
    this.dot = false,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  final double radius;
  final double iconSize;

  /// Shows a small dot, e.g. when filters are on.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: SellerColors.card,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: SellerColors.border),
          borderRadius: BorderRadius.circular(radius),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SvgPicture.asset(
                  'assets/icons/$icon.svg',
                  width: iconSize,
                  height: iconSize,
                ),
                if (dot)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: SellerColors.accent,
                        shape: BoxShape.circle,
                      ),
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

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.controller,
    required this.onChanged,
    required this.onFilter,
    required this.filtered,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilter;
  final bool filtered;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: SellerColors.card,
              border: Border.all(color: SellerColors.border),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                SvgPicture.asset('assets/icons/products_search.svg'),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
                    textInputAction: TextInputAction.search,
                    style: SellerText.body,
                    cursorColor: SellerColors.primary,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: 'Search products',
                      hintStyle: SellerText.body.copyWith(
                        color: SellerColors.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        _IconBox(
          icon: 'products_filter',
          label: 'Filter products',
          size: 52,
          radius: 14,
          iconSize: 22,
          dot: filtered,
          onTap: onFilter,
        ),
      ],
    );
  }
}

class _StatusChips extends StatelessWidget {
  const _StatusChips({required this.selected, required this.onSelected});

  final ProductState? selected;
  final ValueChanged<ProductState?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          SellerChoiceChip(
            label: 'All',
            selected: selected == null,
            onTap: () => onSelected(null),
          ),
          for (final s in ProductState.values) ...[
            const SizedBox(width: 8),
            SellerChoiceChip(
              label: s.label,
              selected: selected == s,
              onTap: () => onSelected(s),
            ),
          ],
        ],
      ),
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({
    required this.count,
    required this.sort,
    required this.onSort,
  });

  final int count;
  final ProductSort sort;
  final VoidCallback onSort;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            count == 1 ? '1 product' : '$count products',
            style: SellerText.label.copyWith(color: SellerColors.muted),
          ),
        ),
        Semantics(
          button: true,
          label: 'Sort by ${sort.label}',
          excludeSemantics: true,
          child: InkWell(
            onTap: onSort,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Text(
                    sort.label,
                    style: SellerText.label.copyWith(
                      color: SellerColors.greenText,
                    ),
                  ),
                  const SizedBox(width: 4),
                  SvgPicture.asset('assets/icons/products_sort_down.svg'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.onEdit,
    required this.onMore,
  });

  final FarmerProduct product;
  final VoidCallback onEdit;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SellerColors.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Thumb(product: p),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StateBadge(p.state),
                    const SizedBox(height: 4),
                    Text(
                      p.name,
                      style: SellerText.subhead,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      p.price == null
                          ? 'No price yet'
                          : '${formatDollars(p.price!, cents: true)}'
                                ' / ${p.unit ?? 'unit'}',
                      style: SellerText.subhead.copyWith(
                        color: p.price == null
                            ? SellerColors.muted
                            : SellerColors.greenText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(_note(p), style: SellerText.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _StockBar(product: p)),
              _IconBox(icon: 'products_edit', label: 'Edit', onTap: onEdit),
              const SizedBox(width: 8),
              _IconBox(
                icon: 'products_more',
                label: 'More options for ${p.name}',
                onTap: onMore,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Orders are not stored yet; scheduled listings say when they start.
  static String _note(FarmerProduct p) {
    if (p.state == ProductState.scheduled && p.publishAt != null) {
      final at = p.publishAt!;
      return 'Goes on sale ${at.day}/${at.month}/${at.year}';
    }
    return 'No orders yet';
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.product});

  final FarmerProduct product;

  @override
  Widget build(BuildContext context) {
    final url = product.photoUrls.firstOrNull;
    final tint = product.category == 'fruits'
        ? SellerColors.softOrange
        : SellerColors.softGreen;
    final fallback = Center(
      child: Text(product.emoji ?? '🧺', style: const TextStyle(fontSize: 40)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 96,
        height: 96,
        color: tint,
        child: url == null
            ? fallback
            : Image.network(
                url,
                fit: BoxFit.cover,
                cacheWidth: 288,
                loadingBuilder: skeletonImage,
                semanticLabel: product.name,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _StateBadge extends StatelessWidget {
  const _StateBadge(this.state);

  final ProductState state;

  @override
  Widget build(BuildContext context) {
    final (background, text) = switch (state) {
      ProductState.active => (SellerColors.softGreen, SellerColors.greenText),
      ProductState.scheduled => (
        SellerColors.softOrange,
        SellerColors.orangeText,
      ),
      ProductState.outOfStock => (SellerColors.softError, SellerColors.error),
      ProductState.draft ||
      ProductState.paused => (SellerColors.neutral, SellerColors.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(state.label, style: SellerText.micro.copyWith(color: text)),
    );
  }
}

class _StockBar extends StatelessWidget {
  const _StockBar({required this.product});

  final FarmerProduct product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final unit = p.stockUnit ?? p.unit ?? '';
    final qty = p.stockQuantity;
    final (String label, Color color, double fill, Color bar) = switch (p) {
      _ when qty == null => (
        'Stock not set',
        SellerColors.muted,
        0,
        SellerColors.primary,
      ),
      _ when p.isOutOfStock => (
        'No stock left',
        SellerColors.error,
        0,
        SellerColors.primary,
      ),
      _ when p.isLowStock => (
        '${formatQuantity(qty)} $unit left',
        SellerColors.orangeText,
        0.2,
        SellerColors.accent,
      ),
      _ => (
        '${formatQuantity(qty)} $unit in stock',
        SellerColors.greenText,
        0.7,
        SellerColors.primary,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: SellerText.caption.copyWith(color: color),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 5),
        Container(
          width: 120,
          height: 6,
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: SellerColors.neutral,
            borderRadius: BorderRadius.circular(3),
          ),
          child: fill == 0
              ? null
              : Container(
                  width: 120 * fill,
                  decoration: BoxDecoration(
                    color: bar,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });

  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: SellerText.heading, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(body, style: SellerText.caption, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 16),
            SellerSecondaryButton(label: action!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

/// Sheet chrome: the drag handle and a bold title (Figma "Sheet").
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.title,
    required this.children,
    this.gap = 14,
  });

  final String title;
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            28 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: SellerColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              SizedBox(height: gap),
              Text(title, style: SellerText.title),
              for (final child in children) ...[SizedBox(height: gap), child],
            ],
          ),
        ),
      ),
    );
  }
}

class _Filters {
  const _Filters(this.category, this.status, this.sort);

  final String? category;
  final ProductState? status;
  final ProductSort sort;
}

/// Figma "Filter products" sheet.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.categories, required this.initial});

  final List<Category> categories;
  final _Filters initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _category = widget.initial.category;
  late ProductState? _status = widget.initial.status;
  late ProductSort _sort = widget.initial.sort;

  Widget _label(String text) =>
      Text(text, style: SellerText.label.copyWith(color: SellerColors.muted));

  Widget _chips<T>(List<(T, String)> options, T selected, ValueChanged<T> on) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (value, text) in options)
          SellerChoiceChip(
            label: text,
            selected: value == selected,
            onTap: () => setState(() => on(value)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Filter products',
      children: [
        _label('Category'),
        _chips<String?>(
          [(null, 'All'), for (final c in widget.categories) (c.id, c.label)],
          _category,
          (v) => _category = v,
        ),
        _label('Status'),
        _chips<ProductState?>(
          [(null, 'All'), for (final s in ProductState.values) (s, s.label)],
          _status,
          (v) => _status = v,
        ),
        _label('Sort by'),
        _chips<ProductSort>(
          [for (final s in ProductSort.values) (s, s.label)],
          _sort,
          (v) => _sort = v,
        ),
        SellerPrimaryButton(
          label: 'Show products',
          onPressed: () =>
              Navigator.of(context).pop(_Filters(_category, _status, _sort)),
        ),
      ],
    );
  }
}

enum _Action { view, edit, stock, price, pause, publish, delete }

/// Figma "Product actions" sheet, titled with the product's name.
class _ActionsSheet extends StatelessWidget {
  const _ActionsSheet({required this.product});

  final FarmerProduct product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final unit = p.stockUnit ?? p.unit ?? '';
    Widget row(_Action action, String icon, String title, String caption) =>
        _ActionRow(
          icon: icon,
          title: title,
          caption: caption,
          onTap: () => Navigator.of(context).pop(action),
        );
    return _SheetFrame(
      title: p.name,
      gap: 8,
      children: [
        row(
          _Action.view,
          'upload_eye',
          'View product details',
          'See what '
              'customers see',
        ),
        row(
          _Action.edit,
          'products_edit',
          'Edit product',
          'Photos, description and delivery',
        ),
        row(
          _Action.stock,
          'seller_box_q',
          'Update stock',
          p.stockQuantity == null
              ? 'Not set yet'
              : p.isOutOfStock
              ? 'No stock left'
              : '${formatQuantity(p.stockQuantity!)} $unit in stock',
        ),
        row(
          _Action.price,
          'seller_dollar_q',
          'Change price',
          p.price == null
              ? 'Not set yet'
              : '${formatDollars(p.price!, cents: true)} / ${p.unit ?? 'unit'}',
        ),
        switch (p.status) {
          'paused' => row(
            _Action.publish,
            'products_sheet_pause',
            'Resume listing',
            'Show it to customers again',
          ),
          'draft' => row(
            _Action.publish,
            'products_sheet_pause',
            'Publish listing',
            'Put it on sale now',
          ),
          _ => row(
            _Action.pause,
            'products_sheet_pause',
            'Pause listing',
            'Hide it for now',
          ),
        },
        row(
          _Action.delete,
          'products_sheet_trash',
          'Delete product',
          'Remove it permanently',
        ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.caption,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: SellerColors.softGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SvgPicture.asset(
                  'assets/icons/$icon.svg',
                  width: 20,
                  height: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: SellerText.subhead),
                    const SizedBox(height: 2),
                    Text(caption, style: SellerText.caption),
                  ],
                ),
              ),
              SvgPicture.asset('assets/icons/upload_chevron.svg'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for one number (new stock or price); pops it, or null.
class _NumberSheet extends StatefulWidget {
  const _NumberSheet({
    required this.title,
    required this.label,
    this.initial,
    this.prefix,
    this.suffix,
    this.allowZero = false,
  });

  final String title;
  final String label;
  final double? initial;
  final String? prefix;
  final String? suffix;
  final bool allowZero;

  @override
  State<_NumberSheet> createState() => _NumberSheetState();
}

class _NumberSheetState extends State<_NumberSheet> {
  late final _controller = TextEditingController(
    text: widget.initial == null ? '' : formatQuantity(widget.initial!),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(_controller.text.trim());
    final min = widget.allowZero ? 0 : 0.01;
    if (value == null || value < min) {
      setState(
        () => _error = widget.allowZero
            ? 'Enter 0 or more.'
            : 'Enter an amount above 0.',
      );
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: widget.title,
      children: [
        SellerTextField(
          label: widget.label,
          controller: _controller,
          prefix: widget.prefix,
          suffix: widget.suffix,
          error: _error,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          textInputAction: TextInputAction.done,
        ),
        SellerPrimaryButton(label: 'Save', onPressed: _save),
      ],
    );
  }
}
