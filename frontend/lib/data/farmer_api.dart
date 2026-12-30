import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import 'catalog_api.dart';
import 'product_upload.dart';

/// A refused form: the message plus the first error for each field.
class FormApiException extends ApiException {
  const FormApiException(super.message, {this.fieldErrors = const {}});

  /// Keyed by API field, e.g. {'price': 'Enter a selling price.'}; photo
  /// errors such as `photos.0` are folded into `photos`.
  final Map<String, String> fieldErrors;
}

/// One bar of the sales overview chart.
class SalesPoint {
  const SalesPoint(this.label, this.amount);

  factory SalesPoint.fromJson(Map<String, dynamic> json) => SalesPoint(
    json['label'] as String? ?? '',
    (json['amount'] as num?)?.toDouble() ?? 0,
  );

  final String label;
  final double amount;
}

enum SalesPeriod {
  daily('Daily', 'Revenue, today'),
  weekly('Weekly', 'Revenue, last 7 days'),
  monthly('Monthly', 'Revenue, last 6 months');

  const SalesPeriod(this.label, this.caption);
  final String label;
  final String caption;
}

/// A listing as its farmer sees it (FarmerProductResource).
class FarmerProduct {
  const FarmerProduct({
    required this.id,
    required this.status,
    required this.name,
    this.publishAt,
    this.category,
    this.emoji,
    this.description = '',
    this.variety = '',
    this.province,
    this.district = '',
    this.photoUrls = const [],
    this.photoIds = const [],
    this.price,
    this.unit,
    this.minOrder,
    this.wholesalePrice,
    this.bulkDiscount,
    this.stockQuantity,
    this.stockUnit,
    this.lowStockAlert,
    this.harvestedOn,
    this.nextHarvestOn,
    this.availability = 'available',
    this.isOrganic,
    this.chemicalFree,
    this.productionMethod,
    this.qualityGrade,
    this.farmPickup = true,
    this.delivery = true,
    this.deliveryAreas = const [],
    this.deliveryFee,
    this.deliveryTime = '',
    this.pickupLocation = '',
    this.createdAt,
  });

  factory FarmerProduct.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> part(String key) => json[key] is Map<String, dynamic>
        ? json[key] as Map<String, dynamic>
        : const {};
    double? number(Object? v) => (v as num?)?.toDouble();
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final location = part('location');
    final stock = part('stock');
    final quality = part('quality');
    final delivery = part('delivery');
    final photos = [
      for (final p in (json['photos'] as List? ?? const []))
        if (p is Map<String, dynamic> && p['url'] is String) p,
    ];
    return FarmerProduct(
      id: json['id'] as int,
      status: json['status'] as String? ?? 'published',
      publishAt: date(json['publish_at'])?.toLocal(),
      name: json['name'] as String? ?? '',
      category: json['category'] as String?,
      emoji: json['emoji'] as String?,
      description: json['description'] as String? ?? '',
      variety: json['variety'] as String? ?? '',
      province: location['province'] as String?,
      district: location['district'] as String? ?? '',
      photoUrls: [for (final p in photos) p['url'] as String],
      photoIds: [for (final p in photos) (p['id'] as num?)?.toInt() ?? 0],
      price: number(json['price']),
      unit: json['unit'] as String?,
      minOrder: number(json['min_order']),
      wholesalePrice: number(json['wholesale_price']),
      bulkDiscount: (json['bulk_discount'] as num?)?.toInt(),
      stockQuantity: number(stock['quantity']),
      stockUnit: stock['unit'] as String?,
      lowStockAlert: number(stock['alert_below']),
      harvestedOn: date(stock['harvested_on']),
      nextHarvestOn: date(stock['next_harvest_on']),
      availability: stock['availability'] as String? ?? 'available',
      isOrganic: quality['is_organic'] as bool?,
      chemicalFree: quality['chemical_free'] as bool?,
      productionMethod: quality['production_method'] as String?,
      qualityGrade: quality['grade'] as String?,
      farmPickup: delivery['farm_pickup'] as bool? ?? true,
      delivery: delivery['delivery'] as bool? ?? true,
      deliveryAreas: [
        for (final a in (delivery['areas'] as List? ?? const [])) '$a',
      ],
      deliveryFee: number(delivery['fee']),
      deliveryTime: delivery['time'] as String? ?? '',
      pickupLocation: delivery['pickup_location'] as String? ?? '',
      createdAt: date(json['created_at']),
    );
  }

  final int id;

  /// published, scheduled, draft or paused.
  final String status;
  final DateTime? publishAt;
  final String name;

  /// Category slug, e.g. "fruits".
  final String? category;
  final String? emoji;
  final String description;
  final String variety;
  final String? province;
  final String district;
  final List<String> photoUrls;

  /// Server ids of [photoUrls], in the same order.
  final List<int> photoIds;
  final double? price;
  final String? unit;
  final double? minOrder;
  final double? wholesalePrice;
  final int? bulkDiscount;
  final double? stockQuantity;
  final String? stockUnit;
  final double? lowStockAlert;
  final DateTime? harvestedOn;
  final DateTime? nextHarvestOn;
  final String availability;
  final bool? isOrganic;
  final bool? chemicalFree;
  final String? productionMethod;
  final String? qualityGrade;
  final bool farmPickup;
  final bool delivery;
  final List<String> deliveryAreas;
  final double? deliveryFee;
  final String deliveryTime;
  final String pickupLocation;
  final DateTime? createdAt;

  bool get isOutOfStock =>
      availability == 'out_of_stock' ||
      (stockQuantity != null && stockQuantity! <= 0);

  /// At or below the farmer's "alert me" level, but not empty.
  bool get isLowStock =>
      !isOutOfStock &&
      stockQuantity != null &&
      lowStockAlert != null &&
      stockQuantity! <= lowStockAlert!;

  /// Scheduled and not on sale yet.
  bool get isUpcoming =>
      status == 'scheduled' &&
      (publishAt == null || publishAt!.isAfter(DateTime.now()));

  ProductState get state {
    if (status == 'draft') return ProductState.draft;
    if (status == 'paused') return ProductState.paused;
    if (isUpcoming) return ProductState.scheduled;
    if (isOutOfStock) return ProductState.outOfStock;
    return ProductState.active;
  }
}

/// How a listing shows on "My products"; also the status filters.
enum ProductState {
  active('Active'),
  scheduled('Scheduled'),
  draft('Draft'),
  paused('Paused'),
  outOfStock('Out of stock');

  const ProductState(this.label);
  final String label;
}

/// GET /api/v1/farmer/dashboard. Orders, sales and stock are not stored by
/// the backend yet, so they arrive as zero, empty or null.
class FarmerDashboard {
  const FarmerDashboard({
    required this.farmName,
    this.farmProvince,
    required this.totalProducts,
    required this.activeProducts,
    required this.totalOrders,
    required this.ordersToday,
    required this.recentOrders,
    required this.totalSales,
    required this.overview,
    this.salesSince,
    this.stockAmount,
    this.stockUnit,
  });

  factory FarmerDashboard.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> part(String key) => json[key] is Map<String, dynamic>
        ? json[key] as Map<String, dynamic>
        : const {};
    int count(Map<String, dynamic> m, String key) =>
        (m[key] as num?)?.toInt() ?? 0;

    final products = part('products');
    final orders = part('orders');
    final sales = part('sales');
    final stock = json['stock'] is Map<String, dynamic>
        ? json['stock'] as Map<String, dynamic>
        : null;
    final overview = sales['overview'] is Map<String, dynamic>
        ? sales['overview'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return FarmerDashboard(
      farmName: part('farm')['name'] as String? ?? '',
      farmProvince: part('farm')['province'] as String?,
      totalProducts: count(products, 'total'),
      activeProducts: count(products, 'active'),
      totalOrders: count(orders, 'total'),
      ordersToday: count(orders, 'today'),
      recentOrders: (orders['recent'] as List?)?.length ?? 0,
      totalSales: (sales['total'] as num?)?.toDouble() ?? 0,
      salesSince: sales['since'] as String?,
      overview: {
        for (final period in SalesPeriod.values)
          period: [
            for (final point in (overview[period.name] as List? ?? const []))
              SalesPoint.fromJson(point as Map<String, dynamic>),
          ],
      },
      stockAmount: (stock?['amount'] as num?)?.toDouble(),
      stockUnit: stock?['unit'] as String?,
    );
  }

  final String farmName;
  final String? farmProvince;
  final int totalProducts;
  final int activeProducts;
  final int totalOrders;
  final int ordersToday;

  /// How many recent orders the server sent; always 0 until orders exist.
  final int recentOrders;
  final double totalSales;

  /// Month the first sale was made, e.g. "July"; null before any sale.
  final String? salesSince;
  final Map<SalesPeriod, List<SalesPoint>> overview;

  /// Null while stock is not tracked.
  final double? stockAmount;
  final String? stockUnit;
}

/// Calls the signed-in farmer's /api/v1/farmer endpoints.
class FarmerApi {
  FarmerApi({http.Client? client}) : _client = client ?? http.Client();

  /// The app-wide instance; tests replace it with one on a MockClient.
  static FarmerApi instance = FarmerApi();

  final http.Client _client;
  static const _timeout = Duration(seconds: 20);

  /// Uploads can carry several photos over a slow connection.
  static const _uploadTimeout = Duration(seconds: 90);

  /// Bumped after the farmer adds a product, so the dashboard reloads.
  static final productsChanged = ValueNotifier<int>(0);

  /// POST /api/v1/farmer/products. Returns the new product's id.
  Future<int> createProduct(String token, NewProduct product) async {
    final json = await _upload(
      token,
      'farmer/products',
      product.toFields(),
      product.photos,
    );
    productsChanged.value++;
    final data = json['data'];
    return data is Map<String, dynamic> ? data['id'] as int? ?? 0 : 0;
  }

  /// POST /api/v1/farmer/products/{id}: the "Edit product" form. Only the
  /// [fields] sent change; [photos] go after the photos kept, and
  /// [removePhotos] are ids of saved photos to delete.
  Future<FarmerProduct> editProduct(
    String token,
    int id, {
    required Map<String, String> fields,
    List<PickedPhoto> photos = const [],
    List<int> removePhotos = const [],
  }) async {
    final json = await _upload(token, 'farmer/products/$id', {
      ...fields,
      for (final (i, photoId) in removePhotos.indexed)
        'remove_photos[$i]': '$photoId',
    }, photos);
    productsChanged.value++;
    return FarmerProduct.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// Sends a multipart POST with `photos[i]` files; returns the body.
  Future<Map<String, dynamic>> _upload(
    String token,
    String path,
    Map<String, String> fields,
    List<PickedPhoto> photos,
  ) async {
    final request = http.MultipartRequest('POST', ApiConfig.endpoint(path))
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      })
      ..fields.addAll(fields);
    for (final (i, photo) in photos.indexed) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'photos[$i]',
          photo.bytes,
          filename: photo.name,
        ),
      );
    }

    final http.Response res;
    try {
      res = await http.Response.fromStream(
        await _client.send(request).timeout(_uploadTimeout),
      ).timeout(_uploadTimeout);
    } on TimeoutException {
      throw const FormApiException('The upload took too long. Try again.');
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
    if (res.statusCode >= 200 && res.statusCode < 300) return json;
    throw _failure(res.statusCode, json, upload: true);
  }

  /// The refusal for a non-2xx response, with field errors from a 422.
  FormApiException _failure(
    int status,
    Map<String, dynamic> json, {
    bool upload = false,
  }) {
    final fields = <String, String>{};
    final errors = json['errors'];
    if (errors is Map<String, dynamic>) {
      errors.forEach((key, messages) {
        final field = key.startsWith('photos.') ? 'photos' : key;
        if (messages is List && messages.isNotEmpty) {
          fields.putIfAbsent(field, () => '${messages.first}');
        }
      });
    }
    return FormApiException(switch (status) {
      401 => 'Your sign-in has expired. Please sign in again.',
      403 => 'This account is not a farmer account.',
      404 => 'This product no longer exists.',
      413 => 'The photos are too large. Try fewer or smaller photos.',
      422 when !upload && fields.length == 1 => fields.values.first,
      422 => 'Please check the highlighted fields.',
      429 => 'Too many requests. Please wait a minute and try again.',
      _ => 'Something went wrong on our side. Please try again.',
    }, fieldErrors: fields);
  }

  /// Sends a JSON request to /api/v1/[path]; returns the decoded body.
  Future<Map<String, dynamic>> _send(
    String method,
    String path,
    String token, [
    Map<String, Object?>? body,
  ]) async {
    final http.Response res;
    try {
      final request = http.Request(method, ApiConfig.endpoint(path))
        ..headers.addAll({
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        });
      if (body != null) request.body = jsonEncode(body);
      res = await http.Response.fromStream(
        await _client.send(request).timeout(_timeout),
      ).timeout(_timeout);
    } on TimeoutException {
      throw const FormApiException('The server took too long to respond.');
    } catch (_) {
      throw const FormApiException(
        'Could not reach the server. Check your internet connection.',
      );
    }
    Map<String, dynamic> json = const {};
    if (res.bodyBytes.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) json = decoded;
      } on FormatException {
        // Handled below.
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return json;
    throw _failure(res.statusCode, json);
  }

  /// GET /api/v1/farmer/products: every listing of this farm, newest first.
  Future<List<FarmerProduct>> products(String token) async {
    final body = await _send('GET', 'farmer/products', token);
    final data = body['data'];
    if (data is! List) {
      throw const FormApiException('Unexpected response from the server.');
    }
    return [
      for (final item in data.whereType<Map<String, dynamic>>())
        FarmerProduct.fromJson(item),
    ];
  }

  /// PATCH /api/v1/farmer/products/{id} with any of `status`, `price`,
  /// `stock_quantity` and `availability`.
  Future<FarmerProduct> updateProduct(
    String token,
    int id,
    Map<String, Object> changes,
  ) async {
    final body = await _send('PATCH', 'farmer/products/$id', token, changes);
    productsChanged.value++;
    return FarmerProduct.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<void> deleteProduct(String token, int id) async {
    await _send('DELETE', 'farmer/products/$id', token);
    productsChanged.value++;
  }

  /// The last dashboard loaded, for screens that need the farm's name.
  FarmerDashboard? lastDashboard;

  Future<FarmerDashboard> dashboard(String token) async {
    final http.Response res;
    try {
      res = await _client
          .get(
            ApiConfig.endpoint('farmer/dashboard'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } catch (_) {
      throw const ApiException(
        'Could not reach the server. Check your internet connection.',
      );
    }

    if (res.statusCode == 401) {
      throw const ApiException(
        'Your sign-in has expired. Please sign in again.',
      );
    }
    if (res.statusCode == 403) {
      throw const ApiException('This account is not a farmer account.');
    }
    if (res.statusCode != 200) {
      throw ApiException('Server error (${res.statusCode}).');
    }

    final body = jsonDecode(utf8.decode(res.bodyBytes));
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Unexpected response from the server.');
    }
    return lastDashboard = FarmerDashboard.fromJson(data);
  }
}

/// "$3,840" for whole dollars, "$8.80" otherwise; with [cents] always
/// two decimals ("$2.00").
String formatDollars(double amount, {bool cents = false}) {
  final total = (amount * 100).round();
  final whole = (total ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  final rest = total % 100;
  return rest == 0 && !cents
      ? '\$$whole'
      : '\$$whole.${rest.toString().padLeft(2, '0')}';
}
