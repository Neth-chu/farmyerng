import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the customer searched for lately, kept on this phone.
class RecentSearches extends ChangeNotifier {
  RecentSearches();

  static RecentSearches instance = RecentSearches();

  static const _key = 'recent_searches_v1';
  static const _max = 5;

  List<String> _terms = const [];
  Future<void>? _loading;

  /// The newest first.
  List<String> get terms => _terms;

  /// Reads the saved searches back, once.
  Future<void> load() => _loading ??= _read();

  Future<void> _read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _terms = prefs.getStringList(_key) ?? const [];
      notifyListeners();
    } catch (_) {
      // Unreadable searches start empty.
    }
  }

  /// Puts [term] on top, once, whatever its capitals.
  Future<void> add(String term) async {
    final clean = term.trim();
    if (clean.isEmpty) return;
    await load();
    _terms = [
      clean,
      ..._terms.where((t) => t.toLowerCase() != clean.toLowerCase()),
    ].take(_max).toList();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, _terms);
    } catch (_) {
      // Still listed for this session.
    }
  }
}
