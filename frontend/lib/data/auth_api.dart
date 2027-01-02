import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'auth_session.dart';
import 'catalog_api.dart' show ApiException;

/// An auth request the server refused, with what the app needs to react.
class AuthApiException extends ApiException {
  const AuthApiException(
    super.message, {
    this.status,
    this.error,
    this.fieldErrors = const {},
    this.retryAfter,
    this.attemptsLeft,
    this.email,
    this.phone,
  });

  /// HTTP status, or null when the server could not be reached.
  final int? status;

  /// Machine-readable reason, e.g. `otp_incorrect`, `email_not_verified`.
  final String? error;

  /// First validation message per field, e.g. {'email': 'already exists'}.
  final Map<String, String> fieldErrors;

  /// Seconds before another code can be requested.
  final int? retryAfter;
  final int? attemptsLeft;

  /// The account's email, for `email_not_verified`.
  final String? email;

  /// The account's phone, for `phone_not_verified`.
  final String? phone;

  bool get isNetwork => status == null;
}

/// A successful sign-in.
class AuthResult {
  const AuthResult({
    required this.token,
    required this.user,
    this.isNewUser = false,
  });

  final String token;
  final AuthUser user;
  final bool isNewUser;
}

/// A code was emailed or texted (or would have been, for unknown
/// addresses and numbers).
class CodeSent {
  const CodeSent({
    required this.email,
    this.resendIn = 60,
    this.expiresIn = 300,
  }) : phone = null;

  /// A code texted to [phone] (international, e.g. +85512345678).
  const CodeSent.phone({
    required String this.phone,
    this.resendIn = 60,
    this.expiresIn = 300,
  }) : email = '';

  final String email;
  final String? phone;

  /// Seconds before "Resend code" is allowed.
  final int resendIn;

  /// Seconds the code stays valid.
  final int expiresIn;
}

/// A new account: signed in already ([session]) when the server has codes
/// turned off, otherwise waiting for the code in [sent].
class SignUpResult {
  const SignUpResult({required this.sent, this.session});

  final CodeSent sent;
  final AuthResult? session;
}

/// Which flow an email code belongs to.
enum CodePurpose {
  verifyEmail('verify_email'),
  resetPassword('reset_password'),

  /// A farmer's phone number, by SMS.
  verifyPhone('verify_phone');

  const CodePurpose(this.value);
  final String value;
}

/// Calls the backend's /api/v1/auth endpoints.
class AuthApi {
  AuthApi({http.Client? client}) : _client = client ?? http.Client();

  /// The app-wide instance; tests replace it with one on a MockClient.
  static AuthApi instance = AuthApi();

  final http.Client _client;
  static const _timeout = Duration(seconds: 20);
  static const deviceName = 'FarmYerng app';

  /// Creates the account and, when the server asks for codes, emails one.
  Future<SignUpResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final body = await _send('POST', 'auth/register', {
      'name': name,
      'email': email,
      'password': password,
      'password_confirmation': password,
      'device_name': deviceName,
    });
    return SignUpResult(
      sent: _codeSent(body, email),
      session: body['token'] is String ? _authResult(body) : null,
    );
  }

  /// Throws [AuthApiException] with error `email_not_verified` (and a fresh
  /// code emailed) when the address still needs its code.
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final body = await _send('POST', 'auth/login', {
      'email': email,
      'password': password,
      'device_name': deviceName,
    });
    return _authResult(body);
  }

  /// Farmer sign-in. [phone] is international, e.g. +85512345678.
  /// Throws [AuthApiException] with error `wrong_account_type` for a
  /// customer account.
  Future<AuthResult> farmerLogin({
    required String phone,
    required String password,
  }) async {
    final body = await _send('POST', 'auth/farmer/login', {
      'phone': phone,
      'password': password,
      'device_name': deviceName,
    });
    return _authResult(body);
  }

  /// Creates a farmer account and, when the server asks for codes, texts one.
  Future<SignUpResult> farmerRegister({
    required String name,
    required String phone,
    required String password,
  }) async {
    final body = await _send('POST', 'auth/farmer/register', {
      'name': name,
      'phone': phone,
      'password': password,
      'password_confirmation': password,
      'device_name': deviceName,
    });
    return SignUpResult(
      sent: _phoneCodeSent(body, phone),
      session: body['token'] is String ? _authResult(body) : null,
    );
  }

  /// Confirms a new farmer's phone and signs in.
  Future<AuthResult> farmerVerifyPhone(String phone, String code) async {
    final body = await _send('POST', 'auth/farmer/verify-otp', {
      'phone': phone,
      'otp': code,
      'device_name': deviceName,
    });
    return _authResult(body);
  }

  Future<CodeSent> farmerResendCode(String phone) async {
    final body = await _send('POST', 'auth/farmer/resend-otp', {
      'phone': phone,
    });
    return _phoneCodeSent(body, phone);
  }

  /// A one-time link to the FarmYerng Telegram bot. After the farmer shares
  /// their number there, the bot sends this phone's code instead of an SMS.
  Future<Uri> farmerTelegramCodeLink(String phone) async {
    final body = await _send('POST', 'auth/farmer/telegram-code', {
      'phone': phone,
    });
    final url = Uri.tryParse('${body['bot_url'] ?? ''}');
    if (url == null || !url.hasScheme) {
      throw const AuthApiException('Unexpected response from the server.');
    }
    return url;
  }

  /// Exchanges a Google ID token for a FarmYerng session.
  Future<AuthResult> google(String idToken) async {
    final body = await _send('POST', 'auth/google', {
      'id_token': idToken,
      'device_name': deviceName,
    });
    return _authResult(body);
  }

  Future<CodeSent> resendCode(String email, CodePurpose purpose) async {
    final body = await _send('POST', 'auth/resend-otp', {
      'email': email,
      'purpose': purpose.value,
    });
    return _codeSent(body, email);
  }

  /// Confirms a new account's email and signs in.
  Future<AuthResult> verifyEmail(String email, String code) async {
    final body = await _send('POST', 'auth/verify-otp', {
      'email': email,
      'otp': code,
      'device_name': deviceName,
    });
    return _authResult(body);
  }

  Future<CodeSent> forgotPassword(String email) async {
    final body = await _send('POST', 'auth/forgot-password', {'email': email});
    return _codeSent(body, email);
  }

  /// Returns the reset token needed by [resetPassword].
  Future<String> verifyResetCode(String email, String code) async {
    final body = await _send('POST', 'auth/verify-reset-otp', {
      'email': email,
      'otp': code,
    });
    return body['reset_token'] as String;
  }

  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String password,
  }) async {
    await _send('POST', 'auth/reset-password', {
      'email': email,
      'reset_token': resetToken,
      'password': password,
      'password_confirmation': password,
    });
  }

  /// The profile for [token]; throws with status 401 when it was revoked.
  Future<AuthUser> me(String token) async {
    final body = await _send('GET', 'auth/me', null, token: token);
    return AuthUser.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<void> logout(String token) async {
    await _send('POST', 'auth/logout', null, token: token);
  }

  AuthResult _authResult(Map<String, dynamic> body) => AuthResult(
    token: body['token'] as String,
    user: AuthUser.fromJson(body['user'] as Map<String, dynamic>),
    isNewUser: body['is_new_user'] as bool? ?? false,
  );

  CodeSent _codeSent(Map<String, dynamic> body, String email) => CodeSent(
    email: body['email'] as String? ?? email.trim().toLowerCase(),
    resendIn: body['resend_in'] as int? ?? 60,
    expiresIn: body['expires_in'] as int? ?? 300,
  );

  CodeSent _phoneCodeSent(Map<String, dynamic> body, String phone) =>
      CodeSent.phone(
        phone: body['phone'] as String? ?? phone,
        resendIn: body['resend_in'] as int? ?? 60,
        expiresIn: body['expires_in'] as int? ?? 300,
      );

  Future<Map<String, dynamic>> _send(
    String method,
    String path,
    Map<String, String>? body, {
    String? token,
  }) async {
    final http.Response res;
    try {
      final request = http.Request(method, ApiConfig.endpoint(path))
        ..headers.addAll({
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        });
      if (body != null) request.body = jsonEncode(body);
      res = await http.Response.fromStream(
        await _client.send(request).timeout(_timeout),
      ).timeout(_timeout);
    } on TimeoutException {
      throw const AuthApiException('The server took too long to respond.');
    } catch (_) {
      throw const AuthApiException(
        'Could not reach the server. Check your internet connection.',
      );
    }

    Map<String, dynamic> json = const {};
    if (res.bodyBytes.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) json = decoded;
      } on FormatException {
        // Handled below as an unexpected response.
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return json;
    throw _error(res.statusCode, json);
  }

  AuthApiException _error(int status, Map<String, dynamic> json) {
    final fields = <String, String>{};
    final errors = json['errors'];
    if (errors is Map<String, dynamic>) {
      errors.forEach((field, messages) {
        if (messages is List && messages.isNotEmpty) {
          fields[field] = '${messages.first}';
        }
      });
    }

    final message = switch (status) {
      429 when json['error'] == null =>
        'Too many attempts. Please wait a minute and try again.',
      >= 500 when json['error'] == null =>
        'Something went wrong on our side. Please try again.',
      _ => json['message'] as String? ?? 'Request failed ($status).',
    };

    return AuthApiException(
      message,
      status: status,
      error: json['error'] as String?,
      fieldErrors: fields,
      retryAfter: json['retry_after'] as int?,
      attemptsLeft: json['attempts_left'] as int?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
    );
  }
}
