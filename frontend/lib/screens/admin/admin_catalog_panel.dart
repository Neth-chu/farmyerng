import 'package:flutter/material.dart';

import '../../data/admin_catalog_api.dart';
import '../../data/catalog_api.dart';
import '../../data/models.dart';
import '../../theme/brand.dart';
import '../../widgets/skeleton.dart';

class AdminCatalogPanel extends StatefulWidget {
  const AdminCatalogPanel({super.key, this.api});
  final AdminCatalogApi? api;

  @override
  State<AdminCatalogPanel> createState() => _AdminCatalogPanelState();
}

class _AdminCatalogPanelState extends State<AdminCatalogPanel> {
  late final _api = widget.api ?? AdminCatalogApi();
  final _email = TextEditingController();
  final _password = TextEditingController();
  AdminCatalogPage? _data;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _load({int page = 1, bool login = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (login) {
        await _api.login(_email.text, _password.text);
        _password.clear();
      }
      final data = await _api.fetch(page: page);
      if (mounted) setState(() => _data = data);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException
              ? e.message
              : 'Could not load the catalog. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await _api.logout();
    } catch (_) {
      /* The local session is cleared even when offline. */
    } finally {
      if (mounted) {
        setState(() {
          _data = null;
          _error = null;
          _busy = false;
        });
      }
    }
  }

  Future<void> _edit({AdminListing? listing, Category? category}) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CatalogEditor(
        listing: listing,
        category: category,
        categories: _data!.categories,
        onSave: (values) => listing != null
            ? _api.saveProduct(listing.product.id, values)
            : _api.saveCategory(category?.id, values),
      ),
    );
    if (!mounted) return;
    if (saved == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved to the customer catalog.')),
      );
      await _load(page: _data?.page ?? 1);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Products and categories are shared with the customer home screen. '
          'Only published, available listings appear for customers.',
          style: TextStyle(color: Brand.textMuted, height: 1.5),
        ),
        const SizedBox(height: Spacing.three),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.three),
            child: Text(_error!, style: const TextStyle(color: Brand.red)),
          ),
        // The skeleton below stands in for the first load.
        if (_busy && !(_api.signedIn && data == null))
          const LinearProgressIndicator(),
        if (!_api.signedIn) ...[
          const SizedBox(height: Spacing.three),
          const Text(
            'Admin sign in',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Spacing.three),
          TextField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(
              labelText: 'Admin email',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: Spacing.three),
          TextField(
            controller: _password,
            enabled: !_busy,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) {
              if (!_busy) _load(login: true);
            },
            decoration: const InputDecoration(
              labelText: 'Password',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: Spacing.three),
          FilledButton(
            onPressed: _busy ? null : () => _load(login: true),
            child: const Text('Sign in to catalog'),
          ),
        ] else ...[
          Wrap(
            spacing: Spacing.two,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _load(page: data?.page ?? 1),
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh catalog'),
              ),
              TextButton(
                onPressed: _busy ? null : _logout,
                child: const Text('Sign out'),
              ),
            ],
          ),
          if (data == null && _busy) const _CatalogSkeleton(),
          if (data != null) ...[
            const SizedBox(height: Spacing.four),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: Spacing.three,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Categories',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('Add category'),
                ),
              ],
            ),
            if (data.categories.isEmpty)
              const Text('No categories yet. Add the first category.'),
            for (final category in data.categories)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text(
                  category.emoji,
                  style: const TextStyle(fontSize: 24),
                ),
                title: Text(category.label),
                subtitle: Text(category.id),
                trailing: IconButton(
                  tooltip: 'Edit ${category.label}',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _busy ? null : () => _edit(category: category),
                ),
              ),
            const Divider(color: Brand.border),
            const SizedBox(height: Spacing.three),
            const Text(
              'Farmer products',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            if (data.products.isEmpty)
              const Padding(
                padding: EdgeInsets.all(Spacing.four),
                child: Text(
                  'No products yet. Listings published by farmers will appear here.',
                ),
              ),
            for (final listing in data.products)
              ListTile(
                contentPadding: EdgeInsets.zero,
                isThreeLine: true,
                title: Text(listing.product.name),
                subtitle: Text(
                  '${listing.product.farm}\n\$${listing.product.price.toStringAsFixed(2)} / ${listing.product.unit} · ${listing.status} · ${listing.availability}',
                ),
                trailing: IconButton(
                  tooltip: 'Edit ${listing.product.name}',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _busy ? null : () => _edit(listing: listing),
                ),
              ),
            Wrap(
              spacing: Spacing.three,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: _busy || data.page <= 1
                      ? null
                      : () => _load(page: data.page - 1),
                  child: const Text('Previous'),
                ),
                Text('Page ${data.page} of ${data.lastPage}'),
                OutlinedButton(
                  onPressed: _busy || data.page >= data.lastPage
                      ? null
                      : () => _load(page: data.page + 1),
                  child: const Text('Next'),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

/// Categories and products, while they load.
class _CatalogSkeleton extends StatelessWidget {
  const _CatalogSkeleton();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      label: 'Loading the catalog',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Spacing.four),
          const SkeletonLines([0.3], height: 20),
          for (var i = 0; i < 6; i++)
            const Padding(
              padding: EdgeInsets.only(top: Spacing.four),
              child: Row(
                children: [
                  Bone.circle(32),
                  SizedBox(width: Spacing.three),
                  Expanded(child: SkeletonLines([0.45, 0.7])),
                  SizedBox(width: Spacing.three),
                  Bone(width: 24, height: 24),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CatalogEditor extends StatefulWidget {
  const _CatalogEditor({
    this.listing,
    this.category,
    required this.categories,
    required this.onSave,
  });
  final AdminListing? listing;
  final Category? category;
  final List<Category> categories;
  final Future<void> Function(Map<String, Object?>) onSave;

  @override
  State<_CatalogEditor> createState() => _CatalogEditorState();
}

class _CatalogEditorState extends State<_CatalogEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.listing?.product.name ?? widget.category?.label,
  );
  late final _price = TextEditingController(
    text: widget.listing?.product.price.toStringAsFixed(2),
  );
  late final _emoji = TextEditingController(
    text: widget.category?.emoji ?? '🌱',
  );
  final _slug = TextEditingController();
  late String? _category =
      widget.categories.any((c) => c.id == widget.listing?.product.category)
      ? widget.listing!.product.category
      : null;
  late String _availability = widget.listing?.availability ?? 'available';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [_name, _price, _emoji, _slug]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave({
        'name': _name.text.trim(),
        if (widget.listing != null) ...{
          'price': double.parse(_price.text),
          'category': _category,
          'availability': _availability,
        } else ...{
          'emoji': _emoji.text.trim(),
          if (widget.category == null) 'slug': _slug.text.trim(),
        },
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e is ApiException
              ? e.message
              : 'Could not save. Please try again.';
        });
      }
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(
        widget.listing != null
            ? 'Edit product'
            : widget.category != null
            ? 'Edit category'
            : 'Add category',
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Brand.red)),
                TextFormField(
                  controller: _name,
                  enabled: !_saving,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                if (widget.listing != null) ...[
                  TextFormField(
                    controller: _price,
                    enabled: !_saving,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Price (USD)'),
                    validator: (value) {
                      final price = double.tryParse(value ?? '');
                      return price == null ||
                              !price.isFinite ||
                              price <= 0 ||
                              price > 99999
                          ? 'Enter a price from 0.01 to 99999.'
                          : null;
                    },
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Category'),
                    validator: _required,
                    items: [
                      for (final c in widget.categories)
                        DropdownMenuItem(value: c.id, child: Text(c.label)),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _category = value),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _availability,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Availability',
                    ),
                    items: [
                      for (final status in [
                        'available',
                        'limited',
                        'out_of_stock',
                        'seasonal',
                      ])
                        DropdownMenuItem(
                          value: status,
                          child: Text(status.replaceAll('_', ' ')),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _availability = value!),
                  ),
                ] else ...[
                  if (widget.category == null)
                    TextFormField(
                      controller: _slug,
                      enabled: !_saving,
                      decoration: const InputDecoration(
                        labelText: 'Category ID',
                        hintText: 'fresh-fruit',
                      ),
                      validator: _required,
                    ),
                  TextFormField(
                    controller: _emoji,
                    enabled: !_saving,
                    validator: _required,
                    decoration: const InputDecoration(labelText: 'Emoji'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save changes'),
        ),
      ],
    ),
  );
}
