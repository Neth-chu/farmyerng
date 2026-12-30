import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'auth_session.dart';
import 'catalog_api.dart' show ApiException;

/// A sign-in attempt started on the server, waiting for the customer to tap
/// Start in the Telegram bot.
class TelegramLoginRequest {
  const TelegramLoginRequest({
    required this.code,
    required this.pollToken,
    required this.botUrl,
    required this.pollInterval,
  });

  factory TelegramLoginRequest.fromJson(Map<String, dynamic> json) =>
      TelegramLoginRequest(
        code: json['code'] as String,
        pollToken: json['poll_token'] as String,
        botUrl: Uri.parse(json['bot_url'] as String),
        pollInterval: Duration(seconds: json['poll_interval'] as int? ?? 2),
      );

  final String code;

  /// Secret that proves this app started the request; never shown to anyone.
  final String pollToken;
  final Uri botUrl;
  final Duration pollInterval;
}

sealed class TelegramPollResult {
  const TelegramPollResult();
}

class TelegramPending extends TelegramPollResult {
  const TelegramPending();
}

class TelegramExpired extends TelegramPollResult {
  const TelegramExpired();
}

class TelegramSignedIn extends TelegramPollResult {
  const TelegramSignedIn({
    required this.token,
    required this.user,
    required this.isNewUser,
  });

  final String token;
  final AuthUser user;

  /// True when this Telegram account just created a FarmYerng account.
  final bool isNewUser;
}

/// Calls the backend's /auth/telegram endpoints.
class TelegramAuthApi {
  TelegramAuthApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _timeout = Duration(seconds: 15);

  Future<TelegramLoginRequest> start({String deviceName = 'mobile'}) async {
    final res = await _post('auth/telegram', {'device_name': deviceName});
    if (res.statusCode == 503) {
      throw const ApiException('Telegram sign-in is not available right now.');
    }
    if (res.statusCode != 201) {
      throw ApiException('Server error (${res.statusCode}).');
    }
    final data = _decode(res)['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Unexpected response from the server.');
    }
    return TelegramLoginRequest.fromJson(data);
  }

  Future<TelegramPollResult> poll(TelegramLoginRequest request) async {
    final res = await _post('auth/telegram/poll', {
      'code': request.code,
      'poll_token': request.pollToken,
    });
    switch (res.statusCode) {
      case 202:
        return const TelegramPending();
      case 410:
      case 404:
        return const TelegramExpired();
      case 200:
        final body = _decode(res);
        return TelegramSignedIn(
          token: body['token'] as String,
          user: AuthUser.fromJson(body['user'] as Map<String, dynamic>),
          isNewUser: body['is_new_user'] as bool? ?? false,
        );
      default:
        throw ApiException('Server error (${res.statusCode}).');
    }
  }

  Future<http.Response> _post(String path, Map<String, String> body) async {
    try {
      return await _client
          .post(
            ApiConfig.endpoint(path),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } catch (_) {
      throw const ApiException(
        'Could not reach the server. Check your internet connection.',
      );
    }
  }

  Map<String, dynamic> _decode(http.Response res) {
    final body = jsonDecode(utf8.decode(res.bodyBytes));
    if (body is! Map<String, dynamic>) {
      throw const ApiException('Unexpected response from the server.');
    }
    return body;
  }
}
