import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Color;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import 'cart.dart';
import 'farmer_api.dart' show FormApiException;
import 'invoice.dart';

/// Ways to pay listed at checkout. Cash is always there; the others go
/// through ABA PayWay when the server offers them (PaywayApi.methods).
enum PaymentMethod {
  abaPay('aba_pay', 'ABA PAY', 'Opens ABA Mobile to pay', logo: 'aba'),
  abaKhqr(
    'aba_khqr',
    'ABA KHQR',
    'Pay with ABA Mobile or any bank app',
    logo: 'aba',
  ),
  bakongKhqr(
    'bakong_khqr',
    'Bakong KHQR',
    'Pay with Bakong or any KHQR bank app',
  ),
  card(
    'card',
    'Credit/Debit Card',
    'Visa, Mastercard, UnionPay, JCB',
    logo: 'card',
  ),
  alipay('alipay', 'Alipay', 'Scan to pay with Alipay', logo: 'alipay'),
  wechat('wechat', 'WeChat', 'Scan to pay with WeChat', logo: 'wechat'),
  cash('cash', 'Cash on delivery', 'Pay in cash when your order arrives');

  const PaymentMethod(this.code, this.label, this.description, {this.logo});

  /// The API's `payment_method`.
  final String code;
  final String label;
  final String description;

  /// `assets/images/payments/<logo>.png`, when the logo is a picture.
  final String? logo;
}

/// The two delivery windows the farms offer.
enum DeliverySlot {
  today('today', 'Today', '4:00 – 6:00 PM'),
  tomorrow('tomorrow', 'Tomorrow', '8:00 – 10:00 AM');

  const DeliverySlot(this.code, this.label, this.window);

  final String code;
  final String label;
  final String window;

  /// "Today, 4:00 – 6:00 PM"
  String get summary => '$label, $window';
}

/// Where the order goes. Kept on this phone for the next checkout.
class DeliveryAddress {
  const DeliveryAddress({
    required this.label,
    required this.line,
    required this.phone,
  });

  factory DeliveryAddress.fromJson(Map<String, dynamic> json) =>
      DeliveryAddress(
        label: json['label'] as String? ?? 'Home',
        line: json['line'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
      );

  /// "Home", "Work"…
  final String label;

  /// "Street 271, Phnom Penh"
  final String line;
  final String phone;

  bool get isComplete => line.trim().isNotEmpty && phone.trim().isNotEmpty;

  Map<String, String> toJson() => {
    'label': label,
    'line': line,
    'phone': phone,
  };

  static const _key = 'delivery_address_v1';

  static Future<DeliveryAddress?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      if (saved == null) return null;
      final json = jsonDecode(saved);
      return json is Map<String, dynamic>
          ? DeliveryAddress.fromJson(json)
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(toJson()));
    } catch (_) {
      // Still used for this order.
    }
  }
}

/// The server's answer to a placed order (OrderResource).
class PlacedOrder {
  const PlacedOrder({
    required this.number,
    required this.addressLine,
    required this.paymentMethod,
    required this.total,
    this.id,
  });

  factory PlacedOrder.fromJson(Map<String, dynamic> json) {
    final address = json['address'];
    final payment = json['payment'];
    final method = payment is Map ? payment['method'] : null;
    return PlacedOrder(
      number: json['number'] as String? ?? '',
      addressLine: address is Map ? '${address['line'] ?? ''}' : '',
      paymentMethod:
          PaymentMethod.values.where((m) => m.code == method).firstOrNull ??
          PaymentMethod.cash,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      id: json['id'] as int?,
    );
  }

  final int? id;

  /// ORD-20261227-001
  final String number;
  final String addressLine;
  final PaymentMethod paymentMethod;
  final double total;
}

/// Where an order is (OrderResource `status`).
enum OrderStatus {
  placed('placed', 'Order placed'),
  confirmed('confirmed', 'Confirmed'),
  preparing('preparing', 'Preparing'),
  outForDelivery('out_for_delivery', 'On the way'),
  delivered('delivered', 'Delivered'),
  cancelled('cancelled', 'Cancelled');

  const OrderStatus(this.code, this.label);

  final String code;
  final String label;

  static OrderStatus parse(Object? code) =>
      values.where((s) => s.code == code).firstOrNull ?? placed;

  /// Still on its way to the customer.
  bool get isActive => this != delivered && this != cancelled;
}

/// One product in a placed order.
class OrderLine {
  const OrderLine({
    required this.name,
    required this.unit,
    required this.quantity,
    required this.lineTotal,
    this.emoji,
    this.tint,
    this.farm,
    this.productId,
    this.unitPrice = 0,
    this.category,
  });

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
    name: json['name'] as String? ?? '',
    unit: json['unit'] as String? ?? '',
    quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
    lineTotal: (json['line_total'] as num?)?.toDouble() ?? 0,
    emoji: json['emoji'] as String?,
    tint: _color(json['tint']),
    farm: json['farm'] as String?,
    productId: json['product_id']?.toString(),
    unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0,
    category: json['category'] as String?,
  );

  final String name;
  final String unit;
  final double quantity;
  final double lineTotal;
  final String? emoji;

  /// The listing's card colour; null once the listing is deleted.
  final Color? tint;
  final String? farm;

  /// Null once the listing is deleted.
  final String? productId;
  final double unitPrice;

  /// Only sent with invoices.
  final String? category;

  /// "2 kg", "2 bunches", "1 piece"
  String get amount {
    final n = quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toString();
    final plural = quantity != 1 && !unit.contains(' ') && unit != 'kg';
    final u = !plural
        ? unit
        : unit.endsWith('ch') || unit.endsWith('x')
        ? '${unit}es'
        : '${unit}s';
    return '$n $u'.trim();
  }

  static Color? _color(Object? hex) {
    if (hex is! String) return null;
    final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return v == null ? null : Color(0xFF000000 | v);
  }
}

/// A customer's order as the order screens show it (OrderResource).
class CustomerOrder {
  const CustomerOrder({
    required this.id,
    required this.number,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.addressLine,
    required this.deliveryDate,
    required this.deliveryWindow,
    required this.lines,
    required this.deliveryFee,
    required this.total,
    this.placedAt,
    this.updatedAt,
    this.paymentCheckedAt,
  });

  factory CustomerOrder.fromJson(Map<String, dynamic> json) {
    final payment = json['payment'] is Map ? json['payment'] as Map : const {};
    final address = json['address'] is Map ? json['address'] as Map : const {};
    final delivery = json['delivery'] is Map
        ? json['delivery'] as Map
        : const {};
    return CustomerOrder(
      id: json['id'] as int? ?? 0,
      number: json['number'] as String? ?? '',
      status: OrderStatus.parse(json['status']),
      paymentMethod:
          PaymentMethod.values
              .where((m) => m.code == payment['method'])
              .firstOrNull ??
          PaymentMethod.cash,
      paymentStatus: '${payment['status'] ?? 'unpaid'}',
      addressLine: '${address['line'] ?? ''}',
      deliveryDate: DateTime.tryParse('${delivery['date']}'),
      deliveryWindow: '${delivery['window'] ?? ''}',
      lines: [
        for (final item
            in (json['items'] as List? ?? const [])
                .whereType<Map<String, dynamic>>())
          OrderLine.fromJson(item),
      ],
      deliveryFee: (json['delivery_fee'] as num?)?.toDouble() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      placedAt: DateTime.tryParse('${json['placed_at']}')?.toLocal(),
      updatedAt: DateTime.tryParse('${json['updated_at']}')?.toLocal(),
      paymentCheckedAt: DateTime.tryParse(
        '${payment['checked_at']}',
      )?.toLocal(),
    );
  }

  final int id;
  final String number;
  final OrderStatus status;
  final PaymentMethod paymentMethod;

  /// unpaid, pending, paid, failed, expired, review or refunded.
  final String paymentStatus;
  final String addressLine;
  final DateTime? deliveryDate;
  final String deliveryWindow;
  final List<OrderLine> lines;
  final double deliveryFee;
  final double total;
  final DateTime? placedAt;

  /// When the status last moved.
  final DateTime? updatedAt;

  /// When the online payment was last checked; null for cash.
  final DateTime? paymentCheckedAt;

  /// "Sweet mango + 2 more"
  String get title {
    if (lines.isEmpty) return number;
    final more = lines.length - 1;
    return more == 0 ? lines.first.name : '${lines.first.name} + $more more';
  }
}

/// POST /api/v1/orders for the signed-in customer.
class OrderApi {
  OrderApi({http.Client? client}) : _client = client ?? http.Client();

  /// The app-wide instance; tests replace it with one on a MockClient.
  static OrderApi instance = OrderApi();

  final http.Client _client;
  static const _timeout = Duration(seconds: 20);

  /// Bumped after an order is placed, so "My orders" reloads.
  static final ordersChanged = ValueNotifier<int>(0);

  /// GET /api/v1/orders: the customer's orders, newest first.
  Future<List<CustomerOrder>> orders(String token) async {
    final data = (await _get(token, 'orders'))['data'];
    if (data is! List) {
      throw const FormApiException('Unexpected response from the server.');
    }
    return [
      for (final o in data.whereType<Map<String, dynamic>>())
        CustomerOrder.fromJson(o),
    ];
  }

  /// GET /api/v1/orders/{id}
  Future<CustomerOrder> order(String token, int id) async {
    final data = (await _get(token, 'orders/$id'))['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormApiException('Unexpected response from the server.');
    }
    return CustomerOrder.fromJson(data);
  }

  /// GET /api/v1/invoices: the customer's payments, newest first. Also those
  /// that are not finished, which [orders] leaves out.
  Future<List<Invoice>> invoices(String token) async {
    final data = (await _get(token, 'invoices'))['data'];
    if (data is! List) {
      throw const FormApiException('Unexpected response from the server.');
    }
    return [
      for (final o in data.whereType<Map<String, dynamic>>())
        Invoice.fromJson(o),
    ];
  }

  /// GET /api/v1/invoices/{order id}
  Future<Invoice> invoice(String token, int orderId) async {
    final data = (await _get(token, 'invoices/$orderId'))['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormApiException('Unexpected response from the server.');
    }
    return Invoice.fromJson(data);
  }

  Future<Map<String, dynamic>> _get(String token, String path) async {
    final http.Response res;
    try {
      res = await _client
          .get(
            ApiConfig.endpoint(path),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const FormApiException('The server took too long to respond.');
    } catch (_) {
      throw const FormApiException(
        'Could not reach the server. Check your internet connection.',
      );
    }
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      decoded = null;
    }
    if (res.statusCode == 200 && decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw FormApiException(switch (res.statusCode) {
      401 => 'Your sign-in has expired. Please sign in again.',
      404 => 'This order could not be found.',
      _ => 'Something went wrong on our side. Please try again.',
    });
  }

  /// Places the order. Prices and stock are checked again on the server.
  Future<PlacedOrder> place(
    String token, {
    required List<CartLine> lines,
    required DeliverySlot slot,
    required PaymentMethod method,
    required DeliveryAddress address,
  }) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            ApiConfig.endpoint('orders'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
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
            }),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const FormApiException('The server took too long to respond.');
    } catch (_) {
      throw const FormApiException(
        'Could not reach the server. Check your internet connection.',
      );
    }

    Map<String, dynamic> json = const {};
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) json = decoded;
    } on FormatException {
      // Handled below.
    }
    if (res.statusCode == 201 || res.statusCode == 200) {
      final data = json['data'];
      if (data is Map<String, dynamic>) {
        ordersChanged.value++;
        return PlacedOrder.fromJson(data);
      }
      throw const FormApiException('Unexpected response from the server.');
    }

    final fields = <String, String>{};
    final errors = json['errors'];
    if (errors is Map<String, dynamic>) {
      errors.forEach((key, messages) {
        if (messages is List && messages.isNotEmpty) {
          fields.putIfAbsent(key, () => '${messages.first}');
        }
      });
    }
    throw FormApiException(switch (res.statusCode) {
      401 => 'Your sign-in has expired. Please sign in again.',
      422 when fields.isNotEmpty => fields.values.first,
      429 => 'Too many tries. Please wait a minute and try again.',
      _ => 'Something went wrong on our side. Please try again.',
    }, fieldErrors: fields);
  }
}
