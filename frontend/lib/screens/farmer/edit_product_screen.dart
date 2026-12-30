import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/auth_session.dart';
import '../../data/farmer_api.dart';
import '../../data/models.dart';
import '../../data/product_upload.dart';
import '../../theme/brand.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/seller/seller_form.dart';
import 'upload_product_screen.dart';

/// Asks before deleting [name]; true when the farmer confirms.
Future<bool> confirmProductDelete(BuildContext context, String name) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: SellerColors.card,
      title: Text('Delete $name?', style: SellerText.heading),
      content: const Text(
        'Customers will no longer see it, and its photos are removed. '
        'This cannot be undone.',
        style: SellerText.body,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: SellerColors.error),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return sure == true;
}

/// A photo on the edit form: saved on the server, or just picked.
class _EditPhoto {
  const _EditPhoto.saved(int this.id, String this.url) : picked = null;
  const _EditPhoto.picked(PickedPhoto this.picked) : id = null, url = null;

  final int? id;
  final String? url;
  final PickedPhoto? picked;

  ImageProvider get image =>
      picked == null ? NetworkImage(url!) : MemoryImage(picked!.bytes);
}

/// Figma "05 Edit product": change a saved listing's photos, details,
/// price, stock, quality and delivery. Its status does not change here.
class EditProductScreen extends StatefulWidget {
  const EditProductScreen({super.key, required this.product});

  final FarmerProduct product;

  static Future<void> open(BuildContext context, FarmerProduct product) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditProductScreen(product: product),
      ),
    );
  }

  @override
  State<EditProductScreen> createState() => _EditProductScreenState();
}

class _EditProductScreenState extends State<EditProductScreen> {
  FarmerProduct get _p => widget.product;

  late final _name = TextEditingController(text: _p.name);
  late final _description = TextEditingController(text: _p.description);
  late final _price = TextEditingController(text: _money(_p.price));
  late final _stock = TextEditingController(text: _number(_p.stockQuantity));
  late final _deliveryFee = TextEditingController(text: _money(_p.deliveryFee));
  late final _deliveryTime = TextEditingController(text: _p.deliveryTime);

  late final List<_EditPhoto> _photos = [
    for (final (i, url) in _p.photoUrls.indexed)
      _EditPhoto.saved(_p.photoIds[i], url),
  ];
  List<Category> _categories = const [];
  late String? _category = _p.category;
  late String _unit = _p.unit ?? 'kg';
  late DateTime? _harvestedOn = _p.harvestedOn;
  late bool? _organic = _p.isOrganic;
  late String? _grade = _p.qualityGrade;
  late bool _delivery = _p.delivery;

  Map<String, String> _errors = const {};
  bool _saving = false;
  bool _dirty = false;

  final _keys = <String, GlobalKey>{};
  GlobalKey _key(String field) => _keys.putIfAbsent(field, GlobalKey.new);

  bool get _isDraft => _p.status == 'draft';

  /// The stock unit follows the selling unit unless it was set apart.
  String get _stockUnit =>
      _p.stockUnit == null || _p.stockUnit == _p.unit ? _unit : _p.stockUnit!;

  /// "2.50", or empty when there is no amount.
  static String _money(double? v) => v == null ? '' : v.toStringAsFixed(2);

  static String _number(double? v) => v == null
      ? ''
      : v == v.roundToDouble()
      ? '${v.round()}'
      : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

  @override
  void initState() {
    super.initState();
    for (final c in _controllers) {
      c.addListener(_markDirty);
    }
    _loadCategories();
  }

  List<TextEditingController> get _controllers => [
    _name,
    _description,
    _price,
    _stock,
    _deliveryFee,
    _deliveryTime,
  ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final list = await UploadProductScreen.catalog().fetchCategories();
      if (mounted) setState(() => _categories = list);
    } catch (_) {
      // The current category still shows by its slug.
    }
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  void _change(String field, VoidCallback apply) {
    setState(() {
      apply();
      _dirty = true;
      if (_errors.containsKey(field)) _errors = {..._errors}..remove(field);
    });
  }

  // ---- Photos ---------------------------------------------------------------

  Future<void> _addPhotos() async {
    final source = await showSellerOptions(
      context,
      title: 'Add photos',
      options: const [('camera', 'Take photo'), ('gallery', 'Gallery')],
    );
    if (source == null || !mounted) return;
    final picked = await pickProductPhotos(
      context,
      source == 'camera' ? ImageSource.camera : ImageSource.gallery,
      ProductOptions.maxPhotos - _photos.length,
    );
    if (!mounted || picked.isEmpty) return;
    _change('photos', () => _photos.addAll(picked.map(_EditPhoto.picked)));
  }

  // ---- Pickers --------------------------------------------------------------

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
    _change(field, () => onChosen(value));
  }

  Future<void> _pickHarvestDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year - 2);
    final initial = _harvestedOn ?? now;
    final day = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) ? first : initial,
      firstDate: first,
      lastDate: DateTime(now.year + 3),
    );
    if (day != null && mounted) {
      _change('harvested_on', () => _harvestedOn = day);
    }
  }

  void _stepStock(int by) {
    final now = double.tryParse(_stock.text.trim()) ?? 0;
    final next = (now + by).clamp(0, 9999999).toDouble();
    _stock.text = _number(next);
    _change('stock_quantity', () {});
  }

  // ---- Save -----------------------------------------------------------------

  Map<String, String> _check() {
    final errors = <String, String>{};
    if (_name.text.trim().length < 2) errors['name'] = 'Enter a product name.';
    if (!_isDraft) {
      if (_category == null) errors['category'] = 'Choose a category.';
      if (_photos.isEmpty) {
        errors['photos'] = 'Add at least 1 photo of your product.';
      }
      final price = double.tryParse(_price.text.trim());
      if (price == null || price <= 0) {
        errors['price'] = 'Enter a selling price.';
      }
      if (double.tryParse(_stock.text.trim()) == null) {
        errors['stock_quantity'] = 'Enter the available quantity.';
      }
    }
    return errors;
  }

  void _showErrors(Map<String, String> errors) {
    setState(() => _errors = errors);
    const order = [
      'photos',
      'name',
      'category',
      'description',
      'price',
      'unit',
      'stock_quantity',
      'harvested_on',
      'is_organic',
      'quality_grade',
      'delivery',
      'delivery_fee',
      'delivery_time',
    ];
    final first = order.where(errors.containsKey).firstOrNull;
    final target = first == null ? null : _keys[first]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 300),
        alignment: 0.1,
      );
    }
  }

  Map<String, String> get _fields => {
    'name': _name.text.trim(),
    'category': _category ?? '',
    'description': _description.text.trim(),
    'price': _price.text.trim(),
    'unit': _unit,
    'stock_quantity': _stock.text.trim(),
    'stock_unit': _stockUnit,
    'harvested_on': _harvestedOn == null
        ? ''
        : '${_harvestedOn!.year.toString().padLeft(4, '0')}-'
              '${_harvestedOn!.month.toString().padLeft(2, '0')}-'
              '${_harvestedOn!.day.toString().padLeft(2, '0')}',
    if (_organic != null) 'is_organic': _organic! ? '1' : '0',
    'quality_grade': _grade ?? '',
    'delivery': _delivery ? '1' : '0',
    'delivery_fee': _delivery ? _deliveryFee.text.trim() : '',
    'delivery_time': _delivery ? _deliveryTime.text.trim() : '',
  };

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final errors = _check();
    if (errors.isNotEmpty) {
      _showErrors(errors);
      return;
    }
    final token = AuthSession.instance.token;
    if (token == null) {
      showAuthMessage(context, 'Please sign in again.');
      return;
    }
    final kept = {for (final p in _photos) ?p.id};
    setState(() => _saving = true);
    try {
      await FarmerApi.instance.editProduct(
        token,
        _p.id,
        fields: _fields,
        photos: [for (final p in _photos) ?p.picked],
        removePhotos: [
          for (final id in _p.photoIds)
            if (!kept.contains(id)) id,
        ],
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('${_name.text.trim()} is updated.')),
        );
    } on FormApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (e.fieldErrors.isNotEmpty) _showErrors(e.fieldErrors);
      showAuthMessage(context, e.message);
    }
  }

  Future<void> _delete() async {
    if (!await confirmProductDelete(context, _p.name) || !mounted) return;
    final token = AuthSession.instance.token;
    if (token == null) return;
    setState(() => _saving = true);
    try {
      await FarmerApi.instance.deleteProduct(token, _p.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('${_p.name} was deleted.')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAuthMessage(context, '$e');
    }
  }

  /// Leaves the form, asking first when something was changed.
  Future<void> _leave() async {
    if (!_dirty || _saving) {
      Navigator.of(context).pop();
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SellerColors.card,
        title: const Text('Discard changes?', style: SellerText.heading),
        content: const Text(
          'Your changes to this product will not be saved.',
          style: SellerText.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  // ---- Layout ---------------------------------------------------------------

  static final _decimal = [
    FilteringTextInputFormatter.allow(RegExp(r'^\d{0,7}(\.\d{0,2})?')),
  ];

  Widget _keyed(String field, Widget child) =>
      KeyedSubtree(key: _key(field), child: child);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: SellerColors.surface,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                children: [
                  SellerTopBar(title: 'Edit product', onBack: _leave),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        20,
                        20,
                        24 + MediaQuery.paddingOf(context).bottom,
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _photosSection(),
                          const SizedBox(height: 20),
                          _informationSection(),
                          const SizedBox(height: 20),
                          _priceSection(),
                          const SizedBox(height: 20),
                          _qualitySection(),
                          const SizedBox(height: 20),
                          _deliverySection(),
                          const SizedBox(height: 20),
                          SellerPrimaryButton(
                            label: 'Save changes',
                            busy: _saving,
                            onPressed: _save,
                          ),
                          const SizedBox(height: 12),
                          SellerSecondaryButton(
                            label: 'Cancel',
                            onPressed: _saving ? null : _leave,
                          ),
                          const SizedBox(height: 12),
                          _DeleteButton(onPressed: _saving ? null : _delete),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _photosSection() {
    final error = _errors['photos'];
    return _keyed(
      'photos',
      SellerSection(
        title: 'Photos',
        children: [
          if (_photos.isNotEmpty)
            SizedBox(
              height: 96,
              child: ReorderableListView.builder(
                scrollDirection: Axis.horizontal,
                buildDefaultDragHandles: false,
                itemCount: _photos.length,
                onReorder: (from, to) => _change('photos', () {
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
                      image: _photos[i].image,
                      main: i == 0,
                      onRemove: () =>
                          _change('photos', () => _photos.removeAt(i)),
                    ),
                  ),
                ),
              ),
            ),
          if (error != null)
            Text(
              error,
              style: SellerText.caption.copyWith(color: AuthColors.errorText),
            ),
          SellerSecondaryButton(
            label: 'Add photos',
            icon: 'upload_camera',
            onPressed: _photos.length >= ProductOptions.maxPhotos
                ? null
                : _addPhotos,
          ),
        ],
      ),
    );
  }

  Widget _informationSection() {
    final category = _categories.where((c) => c.id == _category).firstOrNull;
    return SellerSection(
      title: 'Product information',
      children: [
        _keyed(
          'name',
          SellerTextField(
            label: 'Product name *',
            controller: _name,
            error: _errors['name'],
            onChanged: (_) => _change('name', () {}),
          ),
        ),
        _keyed(
          'category',
          SellerSelectField(
            label: _isDraft ? 'Category' : 'Category *',
            value: category?.label ?? _category,
            error: _errors['category'],
            onTap: () => _choose(
              field: 'category',
              title: 'Category',
              options: [for (final c in _categories) (c.id, c.label)],
              selected: _category,
              onChosen: (v) => _category = v,
            ),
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
      ],
    );
  }

  Widget _priceSection() {
    final star = _isDraft ? '' : ' *';
    return SellerSection(
      title: 'Price and stock',
      children: [
        SellerFieldRow(
          left: _keyed(
            'price',
            SellerTextField(
              label: 'Selling price$star',
              controller: _price,
              prefix: r'$',
              hint: '0.00',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: _decimal,
              error: _errors['price'],
              onChanged: (_) => _change('price', () {}),
            ),
          ),
          right: _keyed(
            'unit',
            SellerSelectField(
              label: 'Unit$star',
              value: 'Per $_unit',
              error: _errors['unit'],
              onTap: () => _choose(
                field: 'unit',
                title: 'Unit',
                options: [
                  for (final o in ProductOptions.units)
                    (o.value, 'Per ${o.label}'),
                ],
                selected: _unit,
                onChosen: (v) => _unit = v,
              ),
            ),
          ),
        ),
        _keyed(
          'stock_quantity',
          _StockStepper(
            label: 'Stock ($_stockUnit)',
            controller: _stock,
            error: _errors['stock_quantity'],
            onStep: _stepStock,
            onChanged: () => _change('stock_quantity', () {}),
          ),
        ),
        _keyed(
          'harvested_on',
          SellerSelectField(
            label: 'Harvest date',
            value: _harvestedOn == null ? null : formatDay(_harvestedOn!),
            placeholder: 'Choose a date',
            icon: 'upload_calendar',
            error: _errors['harvested_on'],
            onTap: _pickHarvestDate,
          ),
        ),
      ],
    );
  }

  Widget _qualitySection() {
    return SellerSection(
      title: 'Quality',
      children: [
        _keyed(
          'is_organic',
          SellerChoiceGroup<bool?>(
            label: 'Organic product',
            options: const [(true, 'Yes'), (false, 'No')],
            selected: _organic,
            onSelected: (v) => _change('is_organic', () => _organic = v),
          ),
        ),
        _keyed(
          'quality_grade',
          SellerSelectField(
            label: 'Quality grade',
            value: optionLabel(ProductOptions.grades, _grade),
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
      ],
    );
  }

  Widget _deliverySection() {
    return SellerSection(
      title: 'Delivery',
      children: [
        _keyed(
          'delivery',
          SellerChoiceGroup<bool>(
            label: 'Delivery',
            options: const [(true, 'Yes'), (false, 'No')],
            selected: _delivery,
            onSelected: (v) => _change('delivery', () => _delivery = v),
          ),
        ),
        if (_delivery)
          SellerFieldRow(
            left: _keyed(
              'delivery_fee',
              SellerTextField(
                label: 'Delivery fee',
                controller: _deliveryFee,
                prefix: r'$',
                hint: '0.00',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: _decimal,
                error: _errors['delivery_fee'],
                onChanged: (_) => _change('delivery_fee', () {}),
              ),
            ),
            right: _keyed(
              'delivery_time',
              SellerTextField(
                label: 'Delivery time',
                controller: _deliveryTime,
                hint: '1–2 days',
                error: _errors['delivery_time'],
                textInputAction: TextInputAction.done,
                onChanged: (_) => _change('delivery_time', () {}),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Stock (kg)" with − and + buttons around an editable number (Figma
/// "Quantity input").
class _StockStepper extends StatelessWidget {
  const _StockStepper({
    required this.label,
    required this.controller,
    required this.onStep,
    required this.onChanged,
    this.error,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<int> onStep;
  final VoidCallback onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) {
    Widget round(String icon, String name, Color color, int by) => Semantics(
      button: true,
      label: name,
      excludeSemantics: true,
      child: Material(
        color: color,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onStep(by),
          child: SizedBox.square(
            dimension: 44,
            child: Center(child: SvgPicture.asset('assets/icons/$icon.svg')),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: SellerText.label)),
            round('edit_minus', 'Less stock', SellerColors.neutral, -1),
            SizedBox(
              width: 76,
              child: TextField(
                controller: controller,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(r'^\d{0,7}(\.\d{0,2})?'),
                  ),
                ],
                onChanged: (_) => onChanged(),
                style: SellerText.heading,
                cursorColor: SellerColors.primary,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: '0',
                  hintStyle: SellerText.heading.copyWith(
                    color: SellerColors.muted,
                  ),
                ),
              ),
            ),
            round('edit_plus', 'More stock', SellerColors.accent, 1),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(
            error!,
            style: SellerText.caption.copyWith(color: AuthColors.errorText),
          ),
        ],
      ],
    );
  }
}

/// Red "Delete product" text button with a bin icon.
class _DeleteButton extends StatelessWidget {
  const _DeleteButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: SellerColors.error,
          textStyle: SellerText.subhead.copyWith(fontFamily: Fonts.inter),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('assets/icons/edit_trash.svg'),
            const SizedBox(width: 8),
            const Text('Delete product'),
          ],
        ),
      ),
    );
  }
}
