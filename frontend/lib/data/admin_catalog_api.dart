import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'catalog_api.dart';
import 'models.dart';

class AdminListing {
  const AdminListing(this.product, this.status, this.availability);
  factory AdminListing.fromJson(Map<String, dynamic> json) => AdminListing(
    Product.fromJson(json),
    json['status'] as String,
    json['availability'] as String? ?? 'available',
  );
  final Product product;
  final String status;
  final String availability;
}

class AdminCatalogPage {
  const AdminCatalogPage(
    this.products,
    this.categories,
    this.page,
    this.lastPage,
  );
  final List<AdminListing> products;
  final List<Category> categories;
  final int page;
  final int lastPage;
}

/// A separate in-memory admin session; never replaces the customer's token.
class AdminCatalogApi {
  AdminCatalogApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  String? _token;
  bool get signedIn => _token != null;
  void close() => _client.close();

  Future<void> login(String email, String password) async {
    final body = await _request(
      'POST',
      'auth/login',
      data: {
        'email': email.trim(),
        'password': password,
        'device_name': 'FarmYerng admin',
      },
    );
    _token = body['token'] as String;
    if ((body['user'] as Map)['is_admin'] != true) {
      await logout();
      throw const ApiException('This account does not have admin access.');
    }
  }

  Future<void> logout() async {
    try {
      if (_token != null) await _request('POST', 'auth/logout');
    } finally {
      _token = null;
    }
  }

  Future<AdminCatalogPage> fetch({int page = 1}) async {
    final result = await Future.wait([
      _request('GET', 'admin/products', query: {'page': '$page'}),
      _request('GET', 'categories'),
    ]);
    final meta = result[0]['meta'] as Map;
    return AdminCatalogPage(
      (result[0]['data'] as List)
          .map((p) => AdminListing.fromJson(p as Map<String, dynamic>))
          .toList(),
      (result[1]['data'] as List)
          .map((c) => Category.fromJson(c as Map<String, dynamic>))
          .toList(),
      meta['current_page'] as int,
      meta['last_page'] as int,
    );
  }

  Future<void> saveProduct(String id, Map<String, Object?> data) async {
    await _request('PATCH', 'admin/products/$id', data: data);
  }

  Future<void> saveCategory(String? slug, Map<String, Object?> data) async {
    await _request(
      slug == null ? 'POST' : 'PATCH',
      slug == null
          ? 'admin/categories'
          : 'admin/categories/${Uri.encodeComponent(slug)}',
      data: data,
    );
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, Object?>? data,
    Map<String, String>? query,
  }) async {
    final request = http.Request(method, ApiConfig.endpoint(path, query));
    request.headers.addAll({
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (_token != null) 'Authorization': 'Bearer $_token',
    });
    if (data != null) request.body = jsonEncode(data);
    final http.Response response;
    try {
      response = await (() async => http.Response.fromStream(
        await _client.send(request),
      ))().timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiException(
        'The server took too long to respond. Please try again.',
      );
    } catch (_) {
      throw const ApiException(
        'Could not reach the server. Check your connection.',
      );
    }
    if (response.statusCode == 401) _token = null;
    Map<String, dynamic> body = {};
    if (response.body.isNotEmpty) {
      try {
        body =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      } catch (_) {
        throw const ApiException('Unexpected response from the server.');
      }
    }
    if (response.statusCode >= 400) {
      final errors = body['errors'];
      final message = errors is Map && errors.isNotEmpty
          ? (errors.values.first as List).first.toString()
          : body['message'] as String?;
      throw ApiException(message ?? 'Server error (${response.statusCode}).');
    }
    return body;
  }
}
