import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Products the customer saved with the heart, kept on this phone.
class FavoritesStore extends ChangeNotifier {
  FavoritesStore();

  static FavoritesStore instance = FavoritesStore();

  static const _key = 'favorites_v1';

  final Set<String> _ids = {};
  Future<void>? _loading;

  bool contains(String productId) => _ids.contains(productId);

  /// Saved product ids, the newest first.
  List<String> get ids => _ids.toList().reversed.toList();

  /// Reads the saved favorites back, once.
  Future<void> load() => _loading ??= _read();

  Future<void> _read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _ids.addAll(prefs.getStringList(_key) ?? const []);
      notifyListeners();
    } catch (_) {
      // Unreadable favorites start empty.
    }
  }

  Future<void> toggle(String productId) async {
    // Saving before the old favorites are read would overwrite them.
    await load();
    if (!_ids.remove(productId)) _ids.add(productId);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, _ids.toList());
    } catch (_) {
      // The favorites still work for this session.
    }
  }
}
