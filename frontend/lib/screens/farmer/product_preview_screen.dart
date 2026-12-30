import 'package:flutter/material.dart';

import '../../data/auth_session.dart';
import '../../data/farmer_api.dart';
import '../../data/product_upload.dart';
import '../../theme/brand.dart';
import '../../widgets/farmer_picture.dart';
import '../../widgets/seller/seller_form.dart';

/// Figma "03 Product preview": the listing as customers will see it.
///
/// From the upload form it shows what is typed so far and pops `true` for
/// "Confirm and publish", so the form submits; "Edit product" and Back pop
/// without a result. From "My products" ([ProductPreviewScreen.saved]) it
/// shows a saved listing with no buttons.
class ProductPreviewScreen extends StatefulWidget {
  const ProductPreviewScreen({
    super.key,
    required this.product,
    required String this.confirmLabel,
    this.categoryLabel,
    this.farmName = '',
  }) : photoImages = null;

  /// A saved listing, with its photos from the server.
  ProductPreviewScreen.saved({
    super.key,
    required FarmerProduct listing,
    this.categoryLabel,
    this.farmName = '',
  }) : product = _asForm(listing),
       confirmLabel = null,
       photoImages = [for (final url in listing.photoUrls) NetworkImage(url)];

  final NewProduct product;

  /// "Confirm and publish", "Confirm and schedule" or "Save as draft"; null
  /// hides the buttons.
  final String? confirmLabel;
  final String? categoryLabel;
  final String farmName;

  /// Photos to show instead of the form's picked ones.
  final List<ImageProvider>? photoImages;

  static NewProduct _asForm(FarmerProduct p) {
    String n(double? v) =>
        v == null ? '' : (v == v.roundToDouble() ? '${v.round()}' : '$v');
    return NewProduct(
      status: p.status,
      name: p.name,
      description: p.description,
      variety: p.variety,
      province: p.province,
      district: p.district,
      price: n(p.price),
      unit: p.unit,
      minOrder: n(p.minOrder),
      wholesalePrice: n(p.wholesalePrice),
      bulkDiscount: p.bulkDiscount?.toString() ?? '',
      stockQuantity: n(p.stockQuantity),
      stockUnit: p.stockUnit,
      harvestedOn: p.harvestedOn,
      nextHarvestOn: p.nextHarvestOn,
      availability: p.availability,
      isOrganic: p.isOrganic,
      chemicalFree: p.chemicalFree,
      productionMethod: p.productionMethod,
      qualityGrade: p.qualityGrade,
      farmPickup: p.farmPickup,
      delivery: p.delivery,
      deliveryAreas: p.deliveryAreas,
      deliveryFee: n(p.deliveryFee),
      deliveryTime: p.deliveryTime,
      pickupLocation: p.pickupLocation,
    );
  }

  @override
  State<ProductPreviewScreen> createState() => _ProductPreviewScreenState();
}

class _ProductPreviewScreenState extends State<ProductPreviewScreen> {
  /// Which photo fills the big picture; tapping a thumbnail changes it.
  int _shown = 0;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final photos =
        widget.photoImages ??
        [for (final photo in p.photos) MemoryImage(photo.bytes)];
    final price = double.tryParse(p.price.trim());
    final unit = p.unit ?? 'kg';
    final availability = optionLabel(
      ProductOptions.availability,
      p.availability,
    );

    return Scaffold(
      backgroundColor: SellerColors.surface,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                SellerTopBar(
                  title: 'Product preview',
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.only(
                      bottom: 24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      _MainPhoto(
                        photo: photos.isEmpty
                            ? null
                            : photos[_shown.clamp(0, photos.length - 1)],
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (photos.length > 1) ...[
                              _Gallery(
                                photos: photos,
                                shown: _shown,
                                onTap: (i) => setState(() => _shown = i),
                              ),
                              const SizedBox(height: 16),
                            ],
                            _Headline(
                              tags: [?widget.categoryLabel, ?availability],
                              name: p.name.trim().isEmpty
                                  ? 'Product name'
                                  : p.name.trim(),
                              variety: p.variety.trim(),
                              price: price == null || price <= 0
                                  ? null
                                  : formatDollars(price, cents: true),
                              unit: unit,
                            ),
                            if (p.description.trim().isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _Card(
                                title: 'About this product',
                                children: [
                                  Text(
                                    p.description.trim(),
                                    style: SellerText.body.copyWith(
                                      color: SellerColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 16),
                            _details(p),
                            const SizedBox(height: 16),
                            _delivery(p),
                            const SizedBox(height: 16),
                            _Farmer(
                              farm: widget.farmName,
                              province: p.province,
                            ),
                            if (widget.confirmLabel case final label?) ...[
                              const SizedBox(height: 16),
                              SellerPrimaryButton(
                                label: label,
                                onPressed: () =>
                                    Navigator.of(context).pop(true),
                              ),
                              const SizedBox(height: 12),
                              SellerSecondaryButton(
                                label: 'Edit product',
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(NewProduct p) {
    String amount(String value, String? unit) {
      final n = double.tryParse(value.trim());
      if (n == null) return '';
      final text = n == n.roundToDouble() ? '${n.round()}' : '$n';
      return unit == null ? text : '$text $unit';
    }

    final rows = <(String, String)>[
      ('Available stock', amount(p.stockQuantity, p.stockUnit)),
      ('Minimum order', amount(p.minOrder, p.unit)),
      if (p.wholesalePrice.trim().isNotEmpty)
        (
          'Wholesale price',
          '${formatDollars(double.tryParse(p.wholesalePrice) ?? 0, cents: true)}'
              ' / ${p.unit ?? 'kg'}',
        ),
      if (p.bulkDiscount.trim().isNotEmpty)
        ('Bulk discount', '${p.bulkDiscount.trim()}%'),
      ('Harvest date', p.harvestedOn == null ? '' : formatDay(p.harvestedOn!)),
      (
        'Next harvest',
        p.nextHarvestOn == null ? '' : formatDay(p.nextHarvestOn!),
      ),
      ('Grade', optionLabel(ProductOptions.grades, p.qualityGrade) ?? ''),
      (
        'Method',
        optionLabel(ProductOptions.productionMethods, p.productionMethod) ?? '',
      ),
      if (p.isOrganic != null) ('Organic', p.isOrganic! ? 'Yes' : 'No'),
      if (p.chemicalFree != null)
        ('Chemical-free', p.chemicalFree! ? 'Yes' : 'No'),
      (
        'Origin',
        [p.district.trim(), ?p.province].where((s) => s.isNotEmpty).join(', '),
      ),
    ].where((r) => r.$2.isNotEmpty).toList();

    return _Card(
      title: 'Details',
      children: [
        if (rows.isEmpty)
          Text(
            'Add stock, harvest and quality details in the form.',
            style: SellerText.body.copyWith(color: SellerColors.muted),
          ),
        for (final (label, value) in rows) _Row(label, value),
        const Text(
          'Quality details come from the farmer and have not been verified.',
          style: SellerText.caption,
        ),
      ],
    );
  }

  Widget _delivery(NewProduct p) {
    final fee = double.tryParse(p.deliveryFee.trim());
    final home = [
      if (fee != null) fee == 0 ? 'Free' : formatDollars(fee, cents: true),
      if (p.deliveryTime.trim().isNotEmpty) p.deliveryTime.trim(),
    ].join(', ');

    return _Card(
      title: 'Delivery',
      children: [
        _Row(
          'Home delivery',
          p.delivery ? (home.isEmpty ? 'Available' : home) : 'Not available',
        ),
        if (p.delivery && p.deliveryAreas.isNotEmpty)
          _Row('Areas', p.deliveryAreas.join(', ')),
        _Row('Farm pickup', p.farmPickup ? 'Available' : 'Not available'),
        if (p.farmPickup && p.pickupLocation.trim().isNotEmpty)
          _Row('Pickup at', p.pickupLocation.trim()),
      ],
    );
  }
}

class _MainPhoto extends StatelessWidget {
  const _MainPhoto({required this.photo});

  final ImageProvider? photo;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SellerColors.softOrange,
      child: Center(
        child: SizedBox.square(
          dimension: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: photo == null
                ? const Center(
                    child: Text(
                      'Add photos to show your product here.',
                      textAlign: TextAlign.center,
                      style: SellerText.caption,
                    ),
                  )
                : Image(
                    image: ResizeImage.resizeIfNeeded(900, null, photo!),
                    fit: BoxFit.cover,
                    semanticLabel: 'Product photo',
                    errorBuilder: (_, _, _) => const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: SellerColors.muted,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery({
    required this.photos,
    required this.shown,
    required this.onTap,
  });

  final List<ImageProvider> photos;
  final int shown;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) => Semantics(
          button: true,
          selected: i == shown,
          label: 'Photo ${i + 1} of ${photos.length}',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => onTap(i),
            child: Container(
              width: 72,
              height: 72,
              foregroundDecoration: i == shown
                  ? BoxDecoration(
                      border: Border.all(color: SellerColors.primary, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    )
                  : null,
              decoration: BoxDecoration(
                color: SellerColors.softOrange,
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image(
                image: ResizeImage.resizeIfNeeded(216, null, photos[i]),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({
    required this.tags,
    required this.name,
    required this.variety,
    required this.price,
    required this.unit,
  });

  final List<String> tags;
  final String name;
  final String variety;
  final String? price;
  final String unit;

  static const _display = TextStyle(
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w700,
    color: SellerColors.text,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tags.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final t in tags) _Badge(t)],
          ),
          const SizedBox(height: 8),
        ],
        Text(name, style: _display),
        if (variety.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            variety,
            style: SellerText.body.copyWith(color: SellerColors.muted),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              price ?? 'No price yet',
              style: price == null
                  ? SellerText.body.copyWith(color: SellerColors.muted)
                  : _display.copyWith(color: SellerColors.greenText),
            ),
            if (price != null) ...[
              const SizedBox(width: 6),
              Text(
                '/ $unit',
                style: SellerText.body.copyWith(color: SellerColors.muted),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Soft green pill (Figma "Status badge", Success).
class _Badge extends StatelessWidget {
  const _Badge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: SellerColors.softGreen,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: SellerText.micro.copyWith(color: SellerColors.greenText),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      SellerSection(title: title, children: children);
}

/// Muted label on the left, value on the right.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: SellerText.body.copyWith(color: SellerColors.muted)),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: SellerText.label,
            ),
          ),
        ),
      ],
    );
  }
}

class _Farmer extends StatelessWidget {
  const _Farmer({required this.farm, required this.province});

  final String farm;
  final String? province;

  @override
  Widget build(BuildContext context) {
    final name = AuthSession.instance.user?.name ?? '';
    final place = [farm, ?province].where((s) => s.isNotEmpty).join(', ');
    return SellerSection(
      title: 'Farmer',
      children: [
        Row(
          children: [
            const ClipOval(
              child: SizedBox.square(dimension: 56, child: FarmerPicture()),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: SellerText.subhead),
                  if (place.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(place, style: SellerText.caption),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
