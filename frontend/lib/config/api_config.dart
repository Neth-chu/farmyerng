import 'package:flutter/foundation.dart';

/// Where the FarmYerng Laravel API lives.
///
/// Override at build time once the backend is deployed:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com
///
/// Defaults point at `php artisan serve` on this computer. The Android
/// emulator reaches the host machine through 10.0.2.2, not localhost.
abstract final class ApiConfig {
  static const _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  /// Google OAuth "Web application" client id. Google issues the ID token
  /// to this id, and the backend accepts only tokens for it
  /// (GOOGLE_CLIENT_IDS). It is public, not a secret. Override with
  /// --dart-define=GOOGLE_SERVER_CLIENT_ID=...
  static const googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '246647604217-qpcohmu1u7mal7cf94guh9dakhpm87o5.apps.googleusercontent.com',
  );

  static Uri endpoint(String path, [Map<String, String>? query]) {
    final base = Uri.parse(baseUrl);
    return base.replace(
      path: '${base.path}/api/v1/$path'.replaceAll('//', '/'),
      queryParameters: query,
    );
  }
}
