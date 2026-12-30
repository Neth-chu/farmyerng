import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/auth_session.dart';
import '../data/cart.dart';
import '../data/catalog_api.dart';
import '../data/models.dart';
import '../theme/brand.dart';
import '../widgets/cart_confirmation.dart';
import '../widgets/auth/auth_controls.dart';
import '../widgets/round_back_button.dart';
import '../widgets/skeleton.dart';
import '../widgets/summary_card.dart';
import 'checkout_screen.dart';
import 'choose_account_screen.dart';
import 'orders_screen.dart' show orderDate;

const _heading = TextStyle(
  fontSize: 18,
  fontWeight: FontWeight.w700,
  color: SellerColors.text,
);

const _methods = {
  'traditional': 'Traditional',
  'organic': 'Organic',
  'greenhouse': 'Greenhouse',
  'hydroponic': 'Hydroponic',
  'mixed': 'Mixed methods',
};

/// "2", "2.5"
String _qty(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// Figma "Sweet mango detail": photos, price, quantity, what the farmer
/// shared, the farm, delivery, similar products, and Add to cart / Buy now.
///
/// Opens at once with what the card already knows; the rest loads from
/// GET /products/{id}.
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.product,
    this.related = const [],
    this.api,
  });

  final Product product;

  /// Other products to suggest under "You may also like".
  final List<Product> related;

  /// Injected in tests; defaults to the real backend.
  final CatalogApi? api;

  /// Opens the detail of [product]; [all] supplies the suggestions.
  static Future<void> open(
    BuildContext context,
    Product product, {
    List<Product> all = const [],
    CatalogApi? api,
  }) {
    final sameCategory = all.where(
      (p) => p.id != product.id && p.category == product.category,
    );
    final others = all.where(
      (p) => p.id != product.id && p.category != product.category,
    );
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(
          product: product,
          related: [...sameCategory, ...others].take(2).toList(),
          api: api,
        ),
      ),
    );
  }

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late final CatalogApi _api = widget.api ?? CatalogApi();
  ProductDetail? _detail;
  String? _error;
  int _quantity = 1;
  int _photo = 0;

  Product get _product => _detail?.product ?? widget.product;

  /// Highest quantity one order can take: stock or the cart limit.
  int get _max {
    final stock = _detail?.stockQuantity;
    final cap = stock == null ? CartStore.maxQuantity : stock.floor();
    return cap.clamp(1, CartStore.maxQuantity);
  }

  bool get _inStock => _detail?.inStock ?? true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final detail = await _api.fetchProduct(widget.product.id);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _quantity = _quantity.clamp(1, _max);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _addToCart() {
    CartStore.instance.add(_product, quantity: _quantity);
    showCartConfirmation(
      context,
      message:
          '$_quantity ${_product.unit} of ${_product.name} '
          'added to your cart.',
    );
  }

  Future<void> _buyNow() async {
    final navigator = Navigator.of(context);
    if (!AuthSession.instance.isSignedIn) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Sign in to buy. Your cart is saved.'),
            action: SnackBarAction(
              label: 'Sign in',
              onPressed: () => navigator.push(
                MaterialPageRoute<void>(
                  builder: (_) => const ChooseAccountTypeScreen(),
                ),
              ),
            ),
          ),
        );
      return;
    }
    CartStore.instance.add(_product, quantity: _quantity);
    await navigator.push(
      MaterialPageRoute<bool>(builder: (_) => const CheckoutScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _product;
    final d = _detail;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Brand.cream,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 13, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: RoundBackButton(label: 'Back'),
                        ),
                        const SizedBox(height: 20),
                        _Photos(
                          product: p,
                          photos: d?.photos ?? const [],
                          selected: _photo,
                          onSelect: (i) => setState(() => _photo = i),
                        ),
                        const SizedBox(height: 20),
                        if (p.category.isNotEmpty) ...[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _Pill(
                              p.category[0].toUpperCase() +
                                  p.category.substring(1),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        _NameAndPrice(product: p),
                        const SizedBox(height: 20),
                        _QuantityRow(
                          unit: p.unit,
                          name: p.name,
                          quantity: _quantity,
                          max: _max,
                          enabled: _inStock,
                          onChange: (q) => setState(() => _quantity = q),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 20),
                          _LoadError(message: _error!, onRetry: _load),
                        ],
                        if (d != null)
                          ..._details(d)
                        else if (_error == null)
                          const _DetailsSkeleton(),
                        if (widget.related.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const Text('You may also like', style: _heading),
                          const SizedBox(height: 12),
                          _Related(products: widget.related, api: _api),
                        ],
                      ],
                    ),
                  ),
                ),
                _PurchaseBar(
                  unit: p.unit,
                  quantity: _quantity,
                  total: p.price * _quantity,
                  inStock: _inStock,
                  bottomInset: bottomInset,
                  onAddToCart: _addToCart,
                  onBuyNow: _buyNow,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _details(ProductDetail d) {
    final harvested = d.harvestedOn;
    final specs = <(String, String)>[
      if (d.variety != null) ('Variety', d.variety!),
      if (d.origin != null) ('Origin', d.origin!),
      if (harvested != null) ('Harvested', _harvested(harvested)),
      if (d.stockQuantity != null)
        (
          'In stock',
          d.stockQuantity! > 0
              ? '${_qty(d.stockQuantity!)} ${d.stockUnit ?? _product.unit}'
              : 'Sold out',
        ),
    ];
    final method = _methods[d.productionMethod];
    final quality = <(String, String)>[
      if (d.qualityGrade != null) ('Grade', 'Grade ${d.qualityGrade}'),
      if (method != null) ('Farming method', method),
      if (d.isOrganic == true) ('Organic', 'Yes'),
      if (d.chemicalFree == true) ('Chemical free', 'Yes'),
    ];
    final fee = _product.deliveryFee;
    final delivery = <(String, String)>[
      if (d.delivery) ...[
        ('Delivery fee', fee == null || fee == 0 ? 'Free' : dollars(fee)),
        ('Arrives', d.deliveryTime ?? 'Today or tomorrow'),
        if (d.deliveryAreas.isNotEmpty)
          ('Delivers to', d.deliveryAreas.join(', ')),
      ] else
        ('Delivery', 'Not offered'),
      if (d.farmPickup) ('Farm pickup', d.pickupLocation ?? 'Available'),
    ];

    return [
      if (d.description != null) ...[
        const SizedBox(height: 20),
        const Text('About', style: _heading),
        const SizedBox(height: 8),
        Text(
          d.description!,
          style: const TextStyle(
            fontSize: 15,
            height: 22 / 15,
            color: SellerColors.muted,
          ),
        ),
      ],
      if (specs.isNotEmpty) ...[
        const SizedBox(height: 20),
        const Text('Specifications', style: _heading),
        const SizedBox(height: 12),
        _InfoCard(rows: specs),
      ],
      if (quality.isNotEmpty) ...[
        const SizedBox(height: 20),
        const Text('Quality', style: _heading),
        const SizedBox(height: 12),
        _InfoCard(
          rows: quality,
          note: 'Shared by the farmer. Not checked by FarmYerng.',
        ),
      ],
      const SizedBox(height: 20),
      const Text('Farmer', style: _heading),
      const SizedBox(height: 12),
      _FarmCard(farm: _product.farm, place: d.farmProvince ?? d.origin),
      const SizedBox(height: 20),
      const Text('Delivery', style: _heading),
      const SizedBox(height: 12),
      _InfoCard(rows: delivery),
      const SizedBox(height: 12),
      _ReportButton(
        onTap: () => showComingSoon(context, 'Reporting a product'),
      ),
    ];
  }

  String _harvested(DateTime day) {
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(day.year, day.month, day.day)).inDays;
    return switch (days) {
      0 => 'Today',
      1 => 'Yesterday',
      _ => orderDate(day),
    };
  }
}

/// About, specifications and farmer, while they load. The name, price and
/// picture are already known from the list.
class _DetailsSkeleton extends StatelessWidget {
  const _DetailsSkeleton();

  @override
  Widget build(BuildContext context) {
    const row = Row(
      children: [
        Expanded(child: SkeletonLines([0.6])),
        Expanded(child: SkeletonLines([1])),
      ],
    );
    return const Skeleton(
      label: 'Loading product details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 20),
          SkeletonLines([0.25], height: 18),
          SizedBox(height: 12),
          SkeletonLines([1, 0.95, 0.6]),
          SizedBox(height: 24),
          SkeletonLines([0.4], height: 18),
          SizedBox(height: 12),
          SkeletonCard(
            child: Column(
              children: [
                row,
                SizedBox(height: 18),
                row,
                SizedBox(height: 18),
                row,
              ],
            ),
          ),
          SizedBox(height: 24),
          SkeletonLines([0.25], height: 18),
          SizedBox(height: 12),
          SkeletonCard(
            child: Row(
              children: [
                Bone.circle(44),
                SizedBox(width: 12),
                Expanded(child: SkeletonLines([0.5, 0.35])),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The big picture, "1 of 4", and thumbnails when there are several photos.
class _Photos extends StatelessWidget {
  const _Photos({
    required this.product,
    required this.photos,
    required this.selected,
    required this.onSelect,
  });

  final Product product;
  final List<String> photos;
  final int selected;
  final ValueChanged<int> onSelect;

  Widget _picture(String? url, double emojiSize) {
    final emoji = Center(
      child: Text(product.emoji, style: TextStyle(fontSize: emojiSize)),
    );
    if (url == null) return emoji;
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      loadingBuilder: skeletonImage,
      errorBuilder: (_, _, _) => emoji,
    );
  }

  @override
  Widget build(BuildContext context) {
    final index = photos.isEmpty ? 0 : selected.clamp(0, photos.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          image: true,
          label: photos.isEmpty
              ? product.name
              : '${product.name}, photo ${index + 1} of ${photos.length}',
          child: Container(
            height: 260,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: product.tint,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: _picture(photos.isEmpty ? null : photos[index], 120),
                ),
                if (photos.length > 1)
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${index + 1} of ${photos.length}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Brand.textMuted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (photos.length > 1) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              for (final (i, url) in photos.take(4).indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: 'Photo ${i + 1}',
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: () => onSelect(i),
                      child: Container(
                        height: 76,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: product.tint,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: i == index
                                ? SellerColors.secondary
                                : SellerColors.border,
                            width: i == index ? 2 : 1,
                          ),
                        ),
                        child: _picture(url, 36),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: CustomerNavColors.selected,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: SellerColors.greenText,
        ),
      ),
    );
  }
}

class _NameAndPrice extends StatelessWidget {
  const _NameAndPrice({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 12,
      runSpacing: 4,
      children: [
        Text(
          product.name,
          style: const TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w700,
            color: SellerColors.text,
          ),
        ),
        Text.rich(
          TextSpan(
            text: dollars(product.price),
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: SellerColors.secondary,
            ),
            children: [
              TextSpan(
                text: ' / ${product.unit}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: SellerColors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Quantity (kg)" with the 40px − n + stepper.
class _QuantityRow extends StatelessWidget {
  const _QuantityRow({
    required this.unit,
    required this.name,
    required this.quantity,
    required this.max,
    required this.enabled,
    required this.onChange,
  });

  final String unit;
  final String name;
  final int quantity;
  final int max;
  final bool enabled;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    Widget round({
      required String label,
      required String symbol,
      required Color color,
      required Color text,
      required VoidCallback? onTap,
    }) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: onTap == null ? color.withValues(alpha: 0.45) : color,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 40,
            child: Center(
              child: Text(
                symbol,
                style: TextStyle(
                  fontSize: 28,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: text,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Row(
      children: [
        Expanded(child: Text('Quantity ($unit)', style: _heading)),
        round(
          label: 'Remove one $name',
          symbol: '−',
          color: SellerColors.neutral,
          text: SellerColors.text,
          onTap: enabled && quantity > 1 ? () => onChange(quantity - 1) : null,
        ),
        SizedBox(
          width: 37,
          child: Text(
            '$quantity',
            textAlign: TextAlign.center,
            semanticsLabel: '$quantity $unit',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: SellerColors.text,
            ),
          ),
        ),
        round(
          label: 'Add one $name',
          symbol: '+',
          color: SellerColors.accent,
          text: Brand.onGold,
          onTap: enabled && quantity < max
              ? () => onChange(quantity + 1)
              : null,
        ),
      ],
    );
  }
}

/// A white card of label/value rows, with an optional footnote.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.rows, this.note});

  final List<(String, String)> rows;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (label, value)) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    color: SellerColors.muted,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: SellerColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (note != null) ...[
            const SizedBox(height: 12),
            Text(
              note!,
              style: const TextStyle(
                fontSize: 13,
                height: 18 / 13,
                color: Brand.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({required this.farm, this.place});

  final String farm;
  final String? place;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 13, 16, 13),
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(17),
      ),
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
              'assets/icons/customer_nav_home_on.svg',
              width: 21,
              height: 21,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  farm,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: SellerColors.text,
                  ),
                ),
                if (place != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    place!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: SellerColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: 'Message $farm',
            excludeSemantics: true,
            child: Material(
              color: Brand.card,
              shape: const CircleBorder(
                side: BorderSide(color: SellerColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => showComingSoon(context, 'Chat with farmers'),
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: SvgPicture.asset(
                      'assets/icons/product_chat.svg',
                      width: 20,
                      height: 20,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportButton extends StatelessWidget {
  const _ReportButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              'assets/icons/orders_report.svg',
              width: 18,
              height: 18,
            ),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'Report this product',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 20 / 14,
                  fontWeight: FontWeight.w600,
                  color: SellerColors.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: SellerColors.softError,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: SellerColors.error,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}

/// "You may also like": two small product cards.
class _Related extends StatelessWidget {
  const _Related({required this.products, required this.api});

  final List<Product> products;
  final CatalogApi api;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, p) in products.indexed) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(
            child: _RelatedCard(product: p, api: api),
          ),
        ],
        if (products.length == 1) ...[
          const SizedBox(width: 14),
          const Expanded(child: SizedBox()),
        ],
      ],
    );
  }
}

class _RelatedCard extends StatelessWidget {
  const _RelatedCard({required this.product, required this.api});

  final Product product;
  final CatalogApi api;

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
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ProductDetailScreen(product: product, api: api),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 126,
              alignment: Alignment.center,
              color: product.tint,
              child: Text(product.emoji, style: const TextStyle(fontSize: 54)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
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
                  const SizedBox(height: 10),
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
                                    height: 1,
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

/// Figma "Purchase bar": the total for the chosen quantity, Add to cart and
/// Buy now. Pinned under the page.
class _PurchaseBar extends StatelessWidget {
  const _PurchaseBar({
    required this.unit,
    required this.quantity,
    required this.total,
    required this.inStock,
    required this.bottomInset,
    required this.onAddToCart,
    required this.onBuyNow,
  });

  final String unit;
  final int quantity;
  final double total;
  final bool inStock;
  final double bottomInset;
  final VoidCallback onAddToCart;
  final VoidCallback onBuyNow;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(
      fontFamily: Fonts.inter,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 14 + bottomInset),
      decoration: const BoxDecoration(
        color: Brand.cream,
        border: Border(top: BorderSide(color: SellerColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  inStock ? 'Total for $quantity $unit' : 'Out of stock',
                  style: const TextStyle(
                    fontSize: 14,
                    color: SellerColors.muted,
                  ),
                ),
              ),
              if (inStock)
                Text(
                  dollars(total),
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: SellerColors.secondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: inStock ? onAddToCart : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: SellerColors.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: SellerColors.neutral,
                      disabledForegroundColor: SellerColors.muted,
                      shape: const StadiumBorder(),
                      textStyle: label,
                    ),
                    child: const Text('Add to cart'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: inStock ? onBuyNow : null,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AuthColors.chip,
                      foregroundColor: AuthColors.heading,
                      side: const BorderSide(color: AuthColors.border),
                      shape: const StadiumBorder(),
                      textStyle: label.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Buy now'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
