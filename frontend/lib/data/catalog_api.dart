import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'models.dart';

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The product was removed or is no longer listed.
class ProductGoneException extends ApiException {
  const ProductGoneException() : super('This product is no longer for sale.');
}

/// Everything the home screen needs, loaded together.
class Catalog {
  const Catalog({
    required this.categories,
    required this.products,
    required this.farmers,
  });

  final List<Category> categories;
  final List<Product> products;
  final List<Farmer> farmers;
}

/// Reads the public catalogue endpoints of the Laravel API.
class CatalogApi {
  CatalogApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _timeout = Duration(seconds: 15);

  void close() => _client.close();

  Future<Catalog> fetchCatalog() async {
    final results = await Future.wait([
      _getList('categories'),
      _getList('products', {'per_page': '100'}),
      _getList('farmers'),
    ]);
    return Catalog(
      categories: results[0].map(Category.fromJson).toList(),
      products: results[1].map(Product.fromJson).toList(),
      farmers: results[2].map(Farmer.fromJson).toList(),
    );
  }

  /// The products for sale, newest first.
  Future<List<Product>> fetchProducts() async => (await _getList('products', {
    'per_page': '100',
  })).map(Product.fromJson).toList();

  /// The most ordered products; empty while nobody has ordered.
  Future<List<Product>> fetchPopular() async => (await _getList('products', {
    'sort': 'popular',
    'per_page': '4',
  })).map(Product.fromJson).toList();

  /// The products with these [ids], in that order, for the Favorite screen.
  /// Products no longer for sale are left out.
  Future<List<Product>> fetchProductsById(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final listed = {for (final p in await fetchProducts()) p.id: p};
    final found = await Future.wait(
      ids.map((id) async {
        if (listed[id] case final product?) return product;
        try {
          return (await fetchProduct(id)).product;
        } on ProductGoneException {
          return null;
        }
      }),
    );
    return found.nonNulls.toList();
  }

  /// Product categories.
  Future<List<Category>> fetchCategories() async =>
      (await _getList('categories')).map(Category.fromJson).toList();

  /// GET /products/{id}: the full listing for the product detail screen.
  Future<ProductDetail> fetchProduct(String id) async {
    final http.Response res;
    try {
      res = await _client
          .get(
            ApiConfig.endpoint('products/$id'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } catch (_) {
      throw const ApiException(
        'Could not reach the server. Check your internet connection.',
      );
    }
    if (res.statusCode == 404) {
      throw const ProductGoneException();
    }
    if (res.statusCode != 200) {
      throw ApiException('Server error (${res.statusCode}).');
    }
    final body = jsonDecode(utf8.decode(res.bodyBytes));
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Unexpected response from the server.');
    }
    return ProductDetail.fromJson(data);
  }

  Future<List<Map<String, dynamic>>> _getList(
    String path, [
    Map<String, String>? query,
  ]) async {
    final http.Response res;
    try {
      res = await _client
          .get(
            ApiConfig.endpoint(path, query),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } catch (_) {
      throw const ApiException(
        'Could not reach the server. Check your internet connection.',
      );
    }

    if (res.statusCode != 200) {
      throw ApiException('Server error (${res.statusCode}).');
    }

    final body = jsonDecode(utf8.decode(res.bodyBytes));
    final data = body is Map<String, dynamic> ? body['data'] : body;
    if (data is! List) {
      throw const ApiException('Unexpected response from the server.');
    }
    return data.cast<Map<String, dynamic>>();
  }
}
