import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/auth_session.dart';
import '../../data/catalog_api.dart';
import '../../data/farmer_api.dart';
import '../../data/models.dart';
import '../../data/product_upload.dart';
import '../../theme/brand.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/seller/seller_form.dart';
import 'product_preview_screen.dart';

/// Opens the camera (one photo) or the gallery (up to [max] photos).
typedef PhotoPicker =
    Future<List<PickedPhoto>> Function(ImageSource source, int max);

Future<List<PickedPhoto>> _pickWithImagePicker(
  ImageSource source,
  int max,
) async {
  final picker = ImagePicker();
  const width = 1600.0;
  const quality = 85;
  final List<XFile> files;
  if (source == ImageSource.camera || max < 2) {
    final file = await picker.pickImage(
      source: source,
      maxWidth: width,
      imageQuality: quality,
    );
    files = file == null ? const [] : [file];
  } else {
    files = await picker.pickMultiImage(
      limit: max,
      maxWidth: width,
      imageQuality: quality,
    );
  }
  return [
    for (final f in files.take(max))
      PickedPhoto(bytes: await f.readAsBytes(), name: f.name),
  ];
}

/// Asks [UploadProductScreen.pickPhotos] for up to [room] photos, and
/// explains when there is no room left or access was refused.
Future<List<PickedPhoto>> pickProductPhotos(
  BuildContext context,
  ImageSource source,
  int room,
) async {
  if (room <= 0) {
    showAuthMessage(
      context,
      'You can add up to ${ProductOptions.maxPhotos} photos.',
    );
    return const [];
  }
  try {
    final picked = await UploadProductScreen.pickPhotos(source, room);
    return picked.take(room).toList();
  } on PlatformException catch (e) {
    if (context.mounted) {
      final what = source == ImageSource.camera ? 'camera' : 'photos';
      showAuthMessage(
        context,
        e.code.contains('denied')
            ? 'Allow FarmYerng to use the $what in your phone settings.'
            : 'Could not open the '
                  '${source == ImageSource.camera ? 'camera' : 'gallery'}.',
      );
    }
    return const [];
  }
}

/// Figma "02 Upload product": the farmer lists a product for sale.
class UploadProductScreen extends StatefulWidget {
  const UploadProductScreen({super.key, this.farmName = '', this.province});

  /// Shown read-only, from the dashboard.
  final String farmName;

  /// The farm's province, used as the starting choice.
  final String? province;

  /// Replaced in tests, where there is no camera or gallery.
  static PhotoPicker pickPhotos = _pickWithImagePicker;

  /// Replaced in tests; the category list comes from here.
  static CatalogApi Function() catalog = CatalogApi.new;

  static const routeName = '/farmer/upload-product';

  /// Opens the form, filled in from the last dashboard load.
  static Future<void> open(BuildContext context) {
    final farm = FarmerApi.instance.lastDashboard;
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: routeName),
        builder: (_) => UploadProductScreen(
          farmName: farm?.farmName ?? '',
          province: farm?.farmProvince,
        ),
      ),
    );
  }

  @override
  State<UploadProductScreen> createState() => _UploadProductScreenState();
}

class _UploadProductScreenState extends State<UploadProductScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _variety = TextEditingController();
  final _district = TextEditingController();
  final _commune = TextEditingController();
  final _village = TextEditingController();
  late final _farm = TextEditingController(text: widget.farmName);
  final _price = TextEditingController();
  final _minOrder = TextEditingController();
  final _wholesale = TextEditingController();
  final _discount = TextEditingController();
  final _quantity = TextEditingController();
  final _lowStock = TextEditingController();
  final _deliveryFee = TextEditingController();
  final _deliveryTime = TextEditingController();
  final _pickup = TextEditingController();
  late final _phone = TextEditingController(
    text: AuthSession.instance.user?.phone ?? '',
  );

  List<Category> _categories = const [];
  bool _categoriesFailed = false;
  String? _category;
  late String? _province = widget.province;
  final List<PickedPhoto> _photos = [];
  String _unit = 'kg';
  String _stockUnit = 'kg';
  DateTime? _harvestedOn;
  DateTime? _nextHarvest;
  String _availability = 'available';
  bool? _organic;
  bool? _chemicalFree;
  String? _method;
  String? _grade;
  bool _farmPickup = true;
  bool _delivery = true;
  List<String> _areas = const [];
  PublishChoice _publish = PublishChoice.now;
  DateTime? _publishAt;

  Map<String, String> _errors = const {};
  bool _sending = false;

  /// Field → widget key, to scroll to the first error.
  final _keys = <String, GlobalKey>{};
  GlobalKey _key(String field) => _keys.putIfAbsent(field, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() => _categoriesFailed = false);
    try {
      final list = await UploadProductScreen.catalog().fetchCategories();
      if (mounted) setState(() => _categories = list);
    } catch (_) {
      if (mounted) setState(() => _categoriesFailed = true);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name, _description, _variety, _district, _commune, _village, _farm, //
      _price, _minOrder, _wholesale, _discount, _quantity, _lowStock,
      _deliveryFee, _deliveryTime, _pickup, _phone,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _clearError(String field) {
    if (_errors.containsKey(field)) {
      setState(() => _errors = {..._errors}..remove(field));
    }
  }

  // ---- Pickers -------------------------------------------------------------

  Future<void> _addPhotos(ImageSource source) async {
    final picked = await pickProductPhotos(
      context,
      source,
      ProductOptions.maxPhotos - _photos.length,
    );
    if (!mounted || picked.isEmpty) return;
    setState(() => _photos.addAll(picked));
    _clearError('photos');
  }

  Future<void> _choose({
    required String field,
    required String title,
    required List<(String, String)> options,
    required String? selected,
    required ValueChanged<String> onChosen,
  }) async {
    final value = await showSellerOptions(
      context,
      title: title,
      options: options,
      selected: selected,
    );
    if (value == null || !mounted) return;
    setState(() => onChosen(value));
    _clearError(field);
  }

  Future<DateTime?> _pickDate(DateTime? current, {DateTime? first}) {
    final now = DateTime.now();
    final start = first ?? DateTime(now.year - 2);
    final initial = current ?? (now.isBefore(start) ? start : now);
    return showDatePicker(
      context: context,
      initialDate: initial.isBefore(start) ? start : initial,
      firstDate: start,
      lastDate: DateTime(now.year + 3),
    );
  }

  Future<void> _choosePublishTime() async {
    final now = DateTime.now();
    final day = await _pickDate(
      _publishAt ?? now.add(const Duration(days: 1)),
      first: DateTime(now.year, now.month, now.day),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: _publishAt == null
          ? const TimeOfDay(hour: 8, minute: 0)
          : TimeOfDay.fromDateTime(_publishAt!),
    );
    if (time == null || !mounted) return;
    setState(() {
      _publishAt = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      );
      _publish = PublishChoice.schedule;
    });
    _clearError('publish_at');
  }

  // ---- Submit --------------------------------------------------------------

  /// The same rules as the server, so most mistakes show without a request.
  Map<String, String> _check(PublishChoice choice) {
    final errors = <String, String>{};
    double? number(TextEditingController c) => double.tryParse(c.text.trim());

    if (_name.text.trim().length < 2) errors['name'] = 'Enter a product name.';
    if (choice != PublishChoice.draft) {
      if (_category == null) errors['category'] = 'Choose a category.';
      if (_photos.isEmpty) {
        errors['photos'] = 'Add at least 1 photo of your product.';
      }
      final price = number(_price);
      if (price == null || price <= 0) {
        errors['price'] = 'Enter a selling price.';
      }
      if (number(_quantity) == null) {
        errors['stock_quantity'] = 'Enter the available quantity.';
      }
    }
    if (choice == PublishChoice.schedule &&
        (_publishAt == null || !_publishAt!.isAfter(DateTime.now()))) {
      errors['publish_at'] = 'Choose a time in the future.';
    }
    final discount = int.tryParse(_discount.text.trim());
    if (_discount.text.trim().isNotEmpty &&
        (discount == null || discount > 90)) {
      errors['bulk_discount'] = 'Use 0 to 90%.';
    }
    if (_harvestedOn != null &&
        _nextHarvest != null &&
        _nextHarvest!.isBefore(_harvestedOn!)) {
      errors['next_harvest_on'] = 'Must be after the harvest date.';
    }
    return errors;
  }

  Future<void> _submit(PublishChoice choice) async {
    FocusScope.of(context).unfocus();
    final errors = _check(choice);
    if (errors.isNotEmpty) {
      _showErrors(errors);
      return;
    }
    final token = AuthSession.instance.token;
    if (token == null) {
      showAuthMessage(context, 'Please sign in again.');
      return;
    }

    setState(() => _sending = true);
    try {
      await FarmerApi.instance.createProduct(token, _product(choice));
      if (!mounted) return;
      final name = _name.text.trim();
      final navigator = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);
      navigator.pop(true);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(switch (choice) {
              PublishChoice.now => '$name is now for sale.',
              PublishChoice.draft => '$name is saved as a draft.',
              PublishChoice.schedule =>
                '$name will go on sale '
                    '${_formatDateTime(_publishAt!)}.',
            }),
          ),
        );
    } on FormApiException catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      if (e.fieldErrors.isNotEmpty) _showErrors(e.fieldErrors);
      showAuthMessage(context, e.message);
    }
  }

  String get _submitLabel => switch (_publish) {
    PublishChoice.now => 'Publish product',
    PublishChoice.draft => 'Save as draft',
    PublishChoice.schedule => 'Schedule product',
  };

  /// Shows the listing as customers will see it; "Confirm" submits.
  Future<void> _openPreview() async {
    FocusScope.of(context).unfocus();
    final category = _categories.where((c) => c.id == _category).firstOrNull;
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/farmer/product-preview'),
        builder: (_) => ProductPreviewScreen(
          product: _product(_publish),
          categoryLabel: category?.label,
          farmName: widget.farmName,
          confirmLabel: switch (_publish) {
            PublishChoice.now => 'Confirm and publish',
            PublishChoice.draft => 'Save as draft',
            PublishChoice.schedule => 'Confirm and schedule',
          },
        ),
      ),
    );
    if (confirmed == true && mounted) await _submit(_publish);
  }

  void _showErrors(Map<String, String> errors) {
    setState(() => _errors = errors);
    showAuthMessage(context, 'Please check the highlighted fields.');
    // Scroll to the first field with an error, in form order.
    final first = _order.firstWhere(errors.containsKey, orElse: () => '');
    final target = _keys[first]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 300),
        alignment: 0.1,
      );
    }
  }

  static const _order = [
    'name', 'category', 'description', 'variety', 'province', 'district', //
    'commune', 'village', 'photos', 'price', 'unit', 'min_order',
    'wholesale_price', 'bulk_discount', 'stock_quantity', 'stock_unit',
    'low_stock_alert', 'harvested_on', 'next_harvest_on', 'availability',
    'production_method', 'quality_grade', 'delivery_areas', 'delivery_fee',
    'delivery_time', 'pickup_location', 'contact_phone', 'publish_at',
  ];

  NewProduct _product(PublishChoice choice) => NewProduct(
    status: choice.status,
    publishAt: choice == PublishChoice.schedule ? _publishAt : null,
    name: _name.text,
    category: _category,
    description: _description.text,
    variety: _variety.text,
    province: _province,
    district: _district.text,
    commune: _commune.text,
    village: _village.text,
    photos: List.of(_photos),
    price: _price.text,
    unit: _unit,
    minOrder: _minOrder.text,
    wholesalePrice: _wholesale.text,
    bulkDiscount: _discount.text,
    stockQuantity: _quantity.text,
    stockUnit: _stockUnit,
    lowStockAlert: _lowStock.text,
    harvestedOn: _harvestedOn,
    nextHarvestOn: _nextHarvest,
    availability: _availability,
    isOrganic: _organic,
    chemicalFree: _chemicalFree,
    productionMethod: _method,
    qualityGrade: _grade,
    farmPickup: _farmPickup,
    delivery: _delivery,
    deliveryAreas: _areas,
    deliveryFee: _deliveryFee.text,
    deliveryTime: _deliveryTime.text,
    pickupLocation: _pickup.text,
    contactPhone: _phone.text,
  );

  // ---- Layout --------------------------------------------------------------

  static final _decimal = [
    FilteringTextInputFormatter.allow(RegExp(r'^\d{0,7}(\.\d{0,2})?')),
  ];
  static final _whole = [FilteringTextInputFormatter.digitsOnly];

  String? _label(List<Option> options, String? value) =>
      options.where((o) => o.value == value).firstOrNull?.label;

  Widget _keyed(String field, Widget child) =>
      KeyedSubtree(key: _key(field), child: child);

  @override
  Widget build(BuildContext context) {
    final categoryLabel = _categories
        .where((c) => c.id == _category)
        .firstOrNull;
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
                  title: 'Upload your product',
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  // Not lazy: every field stays built, so an error can be
                  // scrolled to.
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      20,
                      20,
                      44 + MediaQuery.paddingOf(context).bottom,
                    ),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Add your agricultural products and start selling to '
                          'customers.',
                          style: TextStyle(
                            fontSize: 15,
                            height: 22 / 15,
                            color: SellerColors.muted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _information(categoryLabel),
                        const SizedBox(height: 20),
                        _photosSection(),
                        const SizedBox(height: 20),
                        _priceSection(),
                        const SizedBox(height: 20),
                        _stockSection(),
                        const SizedBox(height: 20),
                        _qualitySection(),
                        const SizedBox(height: 20),
                        _deliverySection(),
                        const SizedBox(height: 20),
                        _publishingSection(),
                        const SizedBox(height: 20),
                        SellerSecondaryButton(
                          label: 'Preview product listing',
                          icon: 'upload_eye',
                          onPressed: _sending ? null : _openPreview,
                        ),
                        const SizedBox(height: 12),
                        SellerPrimaryButton(
                          label: _submitLabel,
                          busy: _sending,
                          onPressed: () => _submit(_publish),
                        ),
                        if (_publish != PublishChoice.draft) ...[
                          const SizedBox(height: 12),
                          SellerSecondaryButton(
                            label: 'Save as draft',
                            onPressed: _sending
                                ? null
                                : () => _submit(PublishChoice.draft),
                          ),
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

  Widget _information(Category? category) {
    return SellerSection(
      title: '1. Product information',
      children: [
        _keyed(
          'name',
          SellerTextField(
            label: 'Product name *',
            controller: _name,
            hint: 'e.g. Fresh Mango',
            error: _errors['name'],
            onChanged: (_) => _clearError('name'),
            inputFormatters: [LengthLimitingTextInputFormatter(120)],
          ),
        ),
        _keyed(
          'category',
          SellerSelectField(
            label: 'Category *',
            value: category == null
                ? null
                : '${category.emoji} ${category.label}'.trim(),
            placeholder: _categoriesFailed
                ? 'Could not load. Tap to retry'
                : 'Choose',
            error: _errors['category'],
            onTap: () {
              if (_categories.isEmpty) {
                _loadCategories();
                return;
              }
              _choose(
                field: 'category',
                title: 'Category',
                options: [
                  for (final c in _categories)
                    (c.id, '${c.emoji} ${c.label}'.trim()),
                ],
                selected: _category,
                onChosen: (v) => _category = v,
              );
            },
          ),
        ),
        _keyed(
          'description',
          SellerTextArea(
            label: 'Description',
            controller: _description,
            hint: 'Describe quality, freshness and origin.',
            error: _errors['description'],
          ),
        ),
        _keyed(
          'variety',
          SellerTextField(
            label: 'Variety',
            controller: _variety,
            hint: 'e.g. Keo Romeat Mango',
            error: _errors['variety'],
          ),
        ),
        _keyed(
          'province',
          SellerSelectField(
            label: 'Province',
            value: _province,
            error: _errors['province'],
            onTap: () => _choose(
              field: 'province',
              title: 'Province',
              options: [for (final p in ProductOptions.provinces) (p, p)],
              selected: _province,
              onChosen: (v) => _province = v,
            ),
          ),
        ),
        _keyed(
          'district',
          SellerTextField(
            label: 'District',
            controller: _district,
            hint: 'e.g. Phnom Sruoch',
            error: _errors['district'],
          ),
        ),
        SellerFieldRow(
          left: _keyed(
            'commune',
            SellerTextField(
              label: 'Commune',
              controller: _commune,
              hint: 'Optional',
              error: _errors['commune'],
            ),
          ),
          right: _keyed(
            'village',
            SellerTextField(
              label: 'Village',
              controller: _village,
              hint: 'Optional',
              error: _errors['village'],
            ),
          ),
        ),
        if (widget.farmName.isNotEmpty)
          SellerTextField(
            label: 'Farm name',
            controller: _farm,
            readOnly: true,
          ),
      ],
    );
  }

  Widget _photosSection() {
    final error = _errors['photos'];
    return _keyed(
      'photos',
      SellerSection(
        title: '2. Product photos',
        children: [
          CustomPaint(
            painter: DashedBorderPainter(
              color: error == null ? SellerColors.primary : AuthColors.error,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: error == null
                    ? SellerColors.surface
                    : AuthColors.errorSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  SvgPicture.asset('assets/icons/upload_camera_large.svg'),
                  const SizedBox(height: 8),
                  const Text('Add product photos', style: SellerText.subhead),
                  const SizedBox(height: 8),
                  Text(
                    error ?? 'Upload at least 1 photo of your product.',
                    textAlign: TextAlign.center,
                    style: SellerText.caption.copyWith(
                      color: error == null ? null : AuthColors.errorText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _PhotoSourceButton(
                          icon: 'upload_camera',
                          label: 'Take photo',
                          onTap: () => _addPhotos(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PhotoSourceButton(
                          icon: 'upload_gallery',
                          label: 'Gallery',
                          onTap: () => _addPhotos(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_photos.isNotEmpty)
            SizedBox(
              height: 96,
              child: ReorderableListView.builder(
                scrollDirection: Axis.horizontal,
                buildDefaultDragHandles: false,
                itemCount: _photos.length,
                onReorder: (from, to) => setState(() {
                  if (to > from) to--;
                  _photos.insert(to, _photos.removeAt(from));
                }),
                itemBuilder: (context, i) => Padding(
                  key: ObjectKey(_photos[i]),
                  padding: EdgeInsets.only(
                    right: i == _photos.length - 1 ? 0 : 8,
                  ),
                  child: ReorderableDelayedDragStartListener(
                    index: i,
                    child: SellerPhotoTile(
                      image: MemoryImage(_photos[i].bytes),
                      main: i == 0,
                      onRemove: () => setState(() => _photos.removeAt(i)),
                    ),
                  ),
                ),
              ),
            ),
          const Text(
            'Use 1 main photo and 3–5 more. Hold and drag to change the order.',
            style: SellerText.caption,
          ),
        ],
      ),
    );
  }

  Widget _priceSection() {
    final price = double.tryParse(_price.text.trim());
    return SellerSection(
      title: '3. Price',
      children: [
        SellerFieldRow(
          left: _keyed(
            'price',
            SellerTextField(
              label: 'Selling price *',
              controller: _price,
              prefix: r'$ ',
              hint: '0.00',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: _decimal,
              error: _errors['price'],
              onChanged: (_) {
                _clearError('price');
                setState(() {}); // price card
              },
            ),
          ),
          right: _keyed(
            'unit',
            SellerSelectField(
              label: 'Unit *',
              value: 'Per $_unit',
              error: _errors['unit'],
              onTap: () => _choose(
                field: 'unit',
                title: 'Selling unit',
                options: [
                  for (final u in ProductOptions.units)
                    (u.value, 'Per ${u.label}'),
                ],
                selected: _unit,
                onChosen: (v) => _unit = v,
              ),
            ),
          ),
        ),
        _keyed(
          'min_order',
          SellerTextField(
            label: 'Minimum order',
            controller: _minOrder,
            hint: 'Optional',
            suffix: _unit,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: _decimal,
            error: _errors['min_order'],
          ),
        ),
        SellerFieldRow(
          left: _keyed(
            'wholesale_price',
            SellerTextField(
              label: 'Wholesale price',
              controller: _wholesale,
              prefix: r'$ ',
              hint: 'Optional',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: _decimal,
              error: _errors['wholesale_price'],
            ),
          ),
          right: _keyed(
            'bulk_discount',
            SellerTextField(
              label: 'Bulk discount',
              controller: _discount,
              suffix: '%',
              hint: 'Optional',
              keyboardType: TextInputType.number,
              inputFormatters: [..._whole, LengthLimitingTextInputFormatter(2)],
              error: _errors['bulk_discount'],
              onChanged: (_) => _clearError('bulk_discount'),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SellerColors.softGreen,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Price customers see',
                style: SellerText.caption.copyWith(
                  color: SellerColors.greenText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                price == null || price <= 0
                    ? 'Enter a price'
                    : '${formatDollars(price, cents: true)} / $_unit',
                style: SellerText.title.copyWith(color: SellerColors.greenText),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stockSection() {
    return SellerSection(
      title: '4. Stock',
      children: [
        SellerFieldRow(
          left: _keyed(
            'stock_quantity',
            SellerTextField(
              label: 'Available quantity *',
              controller: _quantity,
              hint: '0',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: _decimal,
              error: _errors['stock_quantity'],
              onChanged: (_) => _clearError('stock_quantity'),
            ),
          ),
          right: _keyed(
            'stock_unit',
            SellerSelectField(
              label: 'Stock unit *',
              value: _stockUnit,
              error: _errors['stock_unit'],
              onTap: () => _choose(
                field: 'stock_unit',
                title: 'Stock unit',
                options: [
                  for (final u in ProductOptions.units) (u.value, u.label),
                ],
                selected: _stockUnit,
                onChosen: (v) => _stockUnit = v,
              ),
            ),
          ),
        ),
        _keyed(
          'low_stock_alert',
          SellerTextField(
            label: 'Alert me when stock is below',
            controller: _lowStock,
            hint: 'Optional',
            suffix: _stockUnit,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: _decimal,
            error: _errors['low_stock_alert'],
          ),
        ),
        SellerFieldRow(
          left: _keyed(
            'harvested_on',
            SellerSelectField(
              label: 'Harvest date',
              value: _harvestedOn == null ? null : formatDay(_harvestedOn!),
              icon: 'upload_calendar',
              error: _errors['harvested_on'],
              onTap: () async {
                final d = await _pickDate(_harvestedOn);
                if (d != null && mounted) setState(() => _harvestedOn = d);
              },
            ),
          ),
          right: _keyed(
            'next_harvest_on',
            SellerSelectField(
              label: 'Next harvest',
              value: _nextHarvest == null ? null : formatDay(_nextHarvest!),
              icon: 'upload_calendar',
              error: _errors['next_harvest_on'],
              onTap: () async {
                final d = await _pickDate(_nextHarvest, first: _harvestedOn);
                if (d == null || !mounted) return;
                setState(() => _nextHarvest = d);
                _clearError('next_harvest_on');
              },
            ),
          ),
        ),
        SellerChoiceGroup<String>(
          label: 'Availability',
          options: [
            for (final o in ProductOptions.availability) (o.value, o.label),
          ],
          selected: _availability,
          onSelected: (v) => setState(() => _availability = v),
        ),
      ],
    );
  }

  Widget _qualitySection() {
    return SellerSection(
      title: '5. Quality',
      children: [
        SellerChoiceGroup<bool?>(
          label: 'Organic product',
          options: const [(true, 'Yes'), (false, 'No')],
          selected: _organic,
          onSelected: (v) =>
              setState(() => _organic = _organic == v ? null : v),
        ),
        SellerChoiceGroup<bool?>(
          label: 'Chemical-free',
          options: const [
            (true, 'Yes'),
            (false, 'No'),
            (null, 'Not specified'),
          ],
          selected: _chemicalFree,
          onSelected: (v) => setState(() => _chemicalFree = v),
        ),
        _keyed(
          'production_method',
          SellerSelectField(
            label: 'Production method',
            value: _label(ProductOptions.productionMethods, _method),
            error: _errors['production_method'],
            onTap: () => _choose(
              field: 'production_method',
              title: 'Production method',
              options: [
                for (final o in ProductOptions.productionMethods)
                  (o.value, o.label),
              ],
              selected: _method,
              onChosen: (v) => _method = v,
            ),
          ),
        ),
        _keyed(
          'quality_grade',
          SellerSelectField(
            label: 'Quality grade',
            value: _label(ProductOptions.grades, _grade),
            error: _errors['quality_grade'],
            onTap: () => _choose(
              field: 'quality_grade',
              title: 'Quality grade',
              options: [
                for (final o in ProductOptions.grades) (o.value, o.label),
              ],
              selected: _grade,
              onChosen: (v) => _grade = v,
            ),
          ),
        ),
        _CertificatesRow(onTap: () => showComingSoon(context, 'Certificates')),
      ],
    );
  }

  Widget _deliverySection() {
    return SellerSection(
      title: '6. Delivery',
      children: [
        SellerChoiceGroup<bool>(
          label: 'Farm pickup',
          options: const [(true, 'Yes'), (false, 'No')],
          selected: _farmPickup,
          onSelected: (v) => setState(() => _farmPickup = v),
        ),
        SellerChoiceGroup<bool>(
          label: 'Delivery',
          options: const [(true, 'Yes'), (false, 'No')],
          selected: _delivery,
          onSelected: (v) => setState(() => _delivery = v),
        ),
        if (_delivery) ...[
          _keyed(
            'delivery_areas',
            SellerSelectField(
              label: 'Delivery areas',
              value: _areas.isEmpty ? null : _areas.join(', '),
              error: _errors['delivery_areas'],
              onTap: () async {
                final areas = await showSellerMultiSelect(
                  context,
                  title: 'Delivery areas',
                  options: ProductOptions.provinces,
                  selected: _areas,
                );
                if (areas != null && mounted) setState(() => _areas = areas);
              },
            ),
          ),
          SellerFieldRow(
            left: _keyed(
              'delivery_fee',
              SellerTextField(
                label: 'Delivery fee',
                controller: _deliveryFee,
                prefix: r'$ ',
                hint: '0.00',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: _decimal,
                error: _errors['delivery_fee'],
              ),
            ),
            right: _keyed(
              'delivery_time',
              SellerTextField(
                label: 'Delivery time',
                controller: _deliveryTime,
                hint: 'e.g. 1–2 days',
                inputFormatters: [LengthLimitingTextInputFormatter(40)],
                error: _errors['delivery_time'],
              ),
            ),
          ),
        ],
        if (_farmPickup)
          _keyed(
            'pickup_location',
            SellerTextField(
              label: 'Pickup location',
              controller: _pickup,
              hint: widget.farmName.isEmpty
                  ? 'Where customers collect'
                  : '${widget.farmName}, village or landmark',
              icon: 'upload_pin',
              inputFormatters: [LengthLimitingTextInputFormatter(160)],
              error: _errors['pickup_location'],
            ),
          ),
        _keyed(
          'contact_phone',
          SellerTextField(
            label: 'Contact phone',
            controller: _phone,
            hint: '+855 12 345 678',
            icon: 'upload_phone',
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            error: _errors['contact_phone'],
            onChanged: (_) => _clearError('contact_phone'),
          ),
        ),
      ],
    );
  }

  Widget _publishingSection() {
    return _keyed(
      'publish_at',
      SellerSection(
        title: '7. Publishing',
        children: [
          SellerChoiceGroup<PublishChoice>(
            label: 'When should customers see it?',
            options: [for (final c in PublishChoice.values) (c, c.label)],
            selected: _publish,
            onSelected: (v) {
              if (v == PublishChoice.schedule) {
                _choosePublishTime();
              } else {
                setState(() => _publish = v);
                _clearError('publish_at');
              }
            },
          ),
          if (_publish == PublishChoice.schedule && _publishAt != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Goes on sale ${_formatDateTime(_publishAt!)}',
                    style: SellerText.caption.copyWith(
                      color: SellerColors.greenText,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _choosePublishTime,
                  style: TextButton.styleFrom(
                    foregroundColor: SellerColors.greenText,
                    textStyle: SellerText.label,
                  ),
                  child: const Text('Change'),
                ),
              ],
            ),
          if (_errors['publish_at'] case final error?)
            Text(
              error,
              style: SellerText.caption.copyWith(color: AuthColors.errorText),
            ),
        ],
      ),
    );
  }
}

/// "3 Jan 2027, 8:00 AM"
String _formatDateTime(DateTime d) {
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '${formatDay(d)}, $hour:$minute ${d.hour < 12 ? 'AM' : 'PM'}';
}

class _PhotoSourceButton extends StatelessWidget {
  const _PhotoSourceButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SellerColors.card,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: SellerColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset('assets/icons/$icon.svg'),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SellerText.label.copyWith(
                    color: SellerColors.greenText,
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

class _CertificatesRow extends StatelessWidget {
  const _CertificatesRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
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
              child: SvgPicture.asset('assets/icons/upload_certificate.svg'),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Add certificates', style: SellerText.subhead),
                  SizedBox(height: 2),
                  Text(
                    'Optional. We check them before showing a verified mark.',
                    style: SellerText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SvgPicture.asset('assets/icons/upload_chevron.svg'),
          ],
        ),
      ),
    );
  }
}
