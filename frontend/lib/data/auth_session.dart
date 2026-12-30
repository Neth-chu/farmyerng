import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The signed-in customer or farmer, as returned by the API's UserResource.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.isFarmer = false,
    this.avatar,
    this.emailVerified = false,
    this.telegramUsername,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as int,
    name: json['name'] as String? ?? '',
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    isFarmer: json['account_type'] == 'farmer',
    avatar: json['avatar'] as String?,
    emailVerified: json['email_verified'] as bool? ?? false,
    telegramUsername: json['telegram_username'] as String?,
  );

  final int id;
  final String name;
  final String? email;

  /// International format, e.g. +85512345678.
  final String? phone;

  /// Farmer accounts (with a farm profile) sign in by phone and sell.
  final bool isFarmer;

  /// Profile picture URL (from Google), if any.
  final String? avatar;
  final bool emailVerified;
  final String? telegramUsername;

  /// "DS" for "Dara Sok", for avatars without a picture.
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return letters.isEmpty ? '?' : letters;
  }
}

/// Where the API token is kept between app launches.
abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

/// Android Keystore / iOS Keychain backed storage.
class SecureTokenStore implements TokenStore {
  const SecureTokenStore();

  static const _key = 'auth_token';
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> delete() => _storage.delete(key: _key);
}

/// Keeps the token for this run only (tests, or "Remember Me" off).
class MemoryTokenStore implements TokenStore {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> delete() async => _token = null;
}

/// The current sign-in. With "Remember Me" (the default for Google,
/// Telegram and email codes) the token is saved securely and restored on the
/// next launch; otherwise it lasts until the app closes.
class AuthSession extends ChangeNotifier {
  AuthSession._();

  static final instance = AuthSession._();

  /// Replaced in tests, where the platform keychain is unavailable.
  TokenStore store = const SecureTokenStore();

  String? _token;
  AuthUser? _user;

  String? get token => _token;
  AuthUser? get user => _user;
  bool get isSignedIn => _token != null;

  Future<void> signIn({
    required String token,
    required AuthUser user,
    bool remember = true,
  }) async {
    _token = token;
    _user = user;
    notifyListeners();
    try {
      if (remember) {
        await store.write(token);
      } else {
        await store.delete();
      }
    } catch (e) {
      // Still signed in for this run; only "remember" is lost.
      debugPrint('Could not save the sign-in: $e');
    }
  }

  /// Updates the profile shown in the app (e.g. after GET /auth/me).
  void updateUser(AuthUser user) {
    _user = user;
    notifyListeners();
  }

  /// Loads the saved token, if any. Call [updateUser] once it is checked.
  Future<String?> savedToken() async {
    try {
      return await store.read();
    } catch (e) {
      debugPrint('Could not read the saved sign-in: $e');
      return null;
    }
  }

  Future<void> signOut() async {
    _token = null;
    _user = null;
    notifyListeners();
    try {
      await store.delete();
    } catch (e) {
      debugPrint('Could not clear the saved sign-in: $e');
    }
  }
}
