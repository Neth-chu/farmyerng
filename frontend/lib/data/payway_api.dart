import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import 'auth_session.dart';
import 'cart.dart';
import 'farmer_api.dart' show FormApiException;
import 'order_api.dart';

class PaywayPayment {
  const PaywayPayment({
    required this.id,
    required this.status,
    required this.amount,
    required this.currency,
    required this.expiresAt,
    this.qrImage,
    this.abaDeeplink,
    this.checkoutUrl,
    this.order,
    this.isTest = false,
    this.isBakong = false,
    this.isAbaPay = false,
    this.abaAppStore,
    this.abaPlayStore,
    this.qrString,
    this.merchantName,
  });
  factory PaywayPayment.fromJson(Map<String, dynamic> json) => PaywayPayment(
    id: (json['id'] as num).toInt(),
    status: '${json['status']}',
    amount: (json['amount'] as num).toDouble(),
    currency: '${json['currency']}',
    expiresAt: DateTime.parse('${json['expires_at']}'),
    qrImage: json['qr_image'] as String?,
    abaDeeplink: json['aba_deeplink'] as String?,
    checkoutUrl: json['checkout_url'] as String?,
    isTest: json['is_test'] == true,
    isBakong: json['provider'] == 'bakong',
    isAbaPay: json['method'] == PaymentMethod.abaPay.code,
    abaAppStore: json['aba_app_store'] as String?,
    abaPlayStore: json['aba_play_store'] as String?,
    qrString: json['qr_string'] as String?,
    merchantName: json['merchant_name'] as String?,
    order: json['order'] is Map<String, dynamic>
        ? PlacedOrder.fromJson(json['order'])
        : null,
  );
  final int id;
  final String status, currency;
  final double amount;
  final DateTime expiresAt;
  final String? qrImage, abaDeeplink, checkoutUrl;
  final PlacedOrder? order;

  /// A sample payment from the backend's local test mode; no money moves.
  final bool isTest;

  /// Paid straight to Bakong, so there is no PayWay checkout to open.
  final bool isBakong;

  /// The customer chose ABA PAY, so ABA Mobile opens by itself.
  final bool isAbaPay;

  /// Where to get ABA Mobile when it is not on this phone.
  final String? abaAppStore, abaPlayStore;

  /// KHQR text to draw when the provider sends no picture.
  final String? qrString;

  /// Who the bank app will show as the receiver.
  final String? merchantName;
  bool get paid => status == 'paid' && order != null;
  bool get terminal => ['paid', 'failed', 'expired', 'review'].contains(status);
}

class PaywayApi {
  PaywayApi({http.Client? client}) : _client = client ?? http.Client();
  static PaywayApi instance = PaywayApi();
  final http.Client _client;

  Future<Set<String>> methods() async {
    final data = await _request('payway/methods');
    return ((data['methods'] as List?) ?? []).whereType<String>().toSet();
  }

  Future<PaywayPayment> start({
    required List<CartLine> lines,
    required DeliverySlot slot,
    required PaymentMethod method,
    required DeliveryAddress address,
  }) async {
    final body = <String, dynamic>{
      'payment_method': method.code,
      'delivery_slot': slot.code,
      'address': address.toJson(),
      'items': [
        for (final l in lines)
          {
            'product_id': int.tryParse(l.product.id) ?? l.product.id,
            'quantity': l.quantity,
          },
      ],
    };
    final prefs = await SharedPreferences.getInstance();
    final key = 'payway_attempt_v1_${AuthSession.instance.user?.id}';
    final fingerprint = jsonEncode(body);
    Map<String, dynamic>? saved;
    try {
      saved =
          jsonDecode(prefs.getString(key) ?? 'null') as Map<String, dynamic>?;
    } on FormatException {
      saved = null;
    }
    final random = Random.secure();
    final idempotency = saved?['fingerprint'] == fingerprint
        ? saved!['key'] as String
        : List.generate(
            24,
            (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
          ).join();
    await prefs.setString(
      key,
      jsonEncode({'fingerprint': fingerprint, 'key': idempotency}),
    );
    body['idempotency_key'] = idempotency;
    return PaywayPayment.fromJson(
      await _request('payway/payments', body: body),
    );
  }

  Future<PaywayPayment> check(int id) async =>
      PaywayPayment.fromJson(await _request('payway/payments/$id'));

  /// Marks a sample payment as paid. The server refuses it for real ones.
  Future<PaywayPayment> payTest(int id) async => PaywayPayment.fromJson(
    await _request('payway/payments/$id/test-pay', body: const {}),
  );

  Future<void> finishAttempt() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('payway_attempt_v1_${AuthSession.instance.user?.id}');
  }

  Future<Map<String, dynamic>> _request(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final headers = {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (AuthSession.instance.token != null)
          'Authorization': 'Bearer ${AuthSession.instance.token}',
      };
      final uri = ApiConfig.endpoint(path);
      final response =
          await (body == null
                  ? _client.get(uri, headers: headers)
                  : _client.post(uri, headers: headers, body: jsonEncode(body)))
              .timeout(const Duration(seconds: 45));
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          json is Map &&
          json['data'] is Map<String, dynamic>) {
        return json['data'] as Map<String, dynamic>;
      }
      if (response.statusCode == 401) {
        throw const FormApiException('Please sign in again to pay.');
      }
      if (json is Map &&
          json['message'] is String &&
          [409, 422, 503].contains(response.statusCode)) {
        throw FormApiException(json['message'] as String);
      }
      throw const FormApiException(
        'Could not check payment. Please try again.',
      );
    } on FormApiException {
      rethrow;
    } catch (_) {
      throw const FormApiException(
        'Could not reach the payment service. Please try again.',
      );
    }
  }
}
