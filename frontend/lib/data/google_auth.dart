import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/api_config.dart';
import 'catalog_api.dart' show ApiException;

/// Gets a Google ID token for the backend to verify.
abstract interface class GoogleIdTokenSource {
  /// Shows Google's account picker. Returns null if the person cancels.
  Future<String?> signIn();

  /// Forgets the chosen Google account, so the picker shows next time.
  Future<void> signOut();
}

/// Android reports some failures as "canceled", such as an app whose package
/// name and SHA-1 are not registered in Google Cloud. Only the description
/// tells them apart: "[16] Account reauth failed."
bool _isReauthFailure(GoogleSignInException e) =>
    e.code == GoogleSignInExceptionCode.canceled &&
    (e.description ?? '').toLowerCase().contains('reauth failed');

/// True when the person closed the account picker themselves.
@visibleForTesting
bool isGoogleCancellation(GoogleSignInException e) =>
    e.code == GoogleSignInExceptionCode.canceled && !_isReauthFailure(e);

/// What to tell the person when Google sign-in fails.
@visibleForTesting
String googleErrorMessage(GoogleSignInException e) {
  if (_isReauthFailure(e)) {
    return 'Google couldn’t sign you in to this app. Please try again later '
        'or use another way to sign in.';
  }
  return switch (e.code) {
    GoogleSignInExceptionCode.clientConfigurationError ||
    GoogleSignInExceptionCode.providerConfigurationError =>
      'Google sign-in is not configured correctly for this app.',
    GoogleSignInExceptionCode.interrupted =>
      'Google sign-in was interrupted. Please try again.',
    _ => 'Google sign-in failed. Check your connection and try again.',
  };
}

/// Real Google Sign-In (Credential Manager on Android).
class GoogleAuth implements GoogleIdTokenSource {
  GoogleAuth._();

  /// The app-wide instance; tests replace it.
  static GoogleIdTokenSource instance = GoogleAuth._();

  Future<void>? _init;

  Future<void> _ready() => _init ??= GoogleSignIn.instance.initialize(
    serverClientId: ApiConfig.googleServerClientId.isEmpty
        ? null
        : ApiConfig.googleServerClientId,
  );

  @override
  Future<String?> signIn() async {
    if (ApiConfig.googleServerClientId.isEmpty) {
      throw const ApiException(
        'Google sign-in is not set up in this build yet.',
      );
    }
    try {
      await _ready();
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const ApiException(
          'Google sign-in is not supported on this device.',
        );
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const ApiException('Google did not return a sign-in token.');
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      if (isGoogleCancellation(e)) return null;
      debugPrint('Google sign-in failed: ${e.code} ${e.description}');
      throw ApiException(googleErrorMessage(e));
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _ready();
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      debugPrint('Google sign-out failed: $e');
    }
  }
}
