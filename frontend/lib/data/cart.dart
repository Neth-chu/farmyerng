import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// One product in the cart and how many units of it.
class CartLine {
  CartLine(this.product, this.quantity);

  final Product product;
  int quantity;

  double get total => product.price * quantity;
}

/// The customer's cart, kept on this phone until checkout. Listeners hear
/// every change; [load] reads the saved cart back when the app starts.
class CartStore extends ChangeNotifier {
  CartStore();

  static CartStore instance = CartStore();

  static const _key = 'cart_v1';
  static const maxQuantity = 99;

  final List<CartLine> _lines = [];
  bool _loaded = false;

  List<CartLine> get lines => List.unmodifiable(_lines);
  bool get isEmpty => _lines.isEmpty;

  /// Number of different products.
  int get count => _lines.length;

  int quantityOf(String productId) =>
      _lines.where((l) => l.product.id == productId).firstOrNull?.quantity ?? 0;

  double get subtotal => _lines.fold(0, (sum, l) => sum + l.total);

  /// Each farm delivers once: its highest delivery fee in the cart.
  double get delivery {
    final byFarm = <String, double>{};
    for (final l in _lines) {
      final fee = l.product.deliveryFee ?? 0;
      final farm = l.product.farmerId ?? l.product.farm;
      if (fee > (byFarm[farm] ?? 0)) byFarm[farm] = fee;
    }
    return byFarm.values.fold(0, (sum, fee) => sum + fee);
  }

  double get total => subtotal + delivery;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      if (saved == null) return;
      final list = jsonDecode(saved) as List;
      _lines
        ..clear()
        ..addAll([
          for (final item in list.whereType<Map<String, dynamic>>())
            if (item['product'] is Map<String, dynamic>)
              CartLine(
                Product.fromJson(item['product'] as Map<String, dynamic>),
                ((item['quantity'] as num?)?.toInt() ?? 1).clamp(
                  1,
                  maxQuantity,
                ),
              ),
        ]);
      notifyListeners();
    } catch (_) {
      // A broken saved cart starts empty.
    }
  }

  /// Adds one unit of [product] (or [quantity] units).
  void add(Product product, {int quantity = 1}) {
    final line = _lines.where((l) => l.product.id == product.id).firstOrNull;
    if (line == null) {
      _lines.add(CartLine(product, quantity.clamp(1, maxQuantity)));
    } else {
      line.quantity = (line.quantity + quantity).clamp(1, maxQuantity);
    }
    _changed();
  }

  /// Sets the quantity; 0 removes the product.
  void setQuantity(String productId, int quantity) {
    final line = _lines.where((l) => l.product.id == productId).firstOrNull;
    if (line == null) return;
    if (quantity <= 0) {
      _lines.remove(line);
    } else {
      line.quantity = quantity.clamp(1, maxQuantity);
    }
    _changed();
  }

  /// Puts a removed line back where it was (for "Undo").
  void restore(CartLine line, int index) {
    if (quantityOf(line.product.id) > 0) return;
    _lines.insert(index.clamp(0, _lines.length), line);
    _changed();
  }

  void clear() {
    _lines.clear();
    _changed();
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode([
          for (final l in _lines)
            {'product': l.product.toJson(), 'quantity': l.quantity},
        ]),
      );
    } catch (_) {
      // The cart still works for this session.
    }
  }
}
