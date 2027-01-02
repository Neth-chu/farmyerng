import 'package:flutter/material.dart';

double _toDouble(Object? v) => switch (v) {
  num n => n.toDouble(),
  String s => double.tryParse(s) ?? 0,
  _ => 0,
};

/// Parses "#RRGGBB" from the API; falls back to a soft cream.
Color _toColor(Object? v) {
  if (v is String) {
    final hex = v.replaceFirst('#', '');
    final value = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
    if (value != null) return Color(value);
  }
  return const Color(0xFFF6EBCF);
}

class Category {
  const Category({required this.id, required this.label, required this.emoji});

  /// Client-side "All" filter, not stored in the backend.
  static const all = Category(id: 'all', label: 'All', emoji: '🧺');

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: json['id'].toString(),
    label: json['label'] as String? ?? '',
    emoji: json['emoji'] as String? ?? '',
  );

  final String id;
  final String label;
  final String emoji;
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.emoji,
    required this.tint,
    required this.price,
    required this.unit,
    required this.farm,
    required this.category,
    this.distanceKm,
    this.farmerId,
    this.deliveryFee,
    this.photo,
  });

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: json['id'].toString(),
    name: json['name'] as String? ?? '',
    emoji: json['emoji'] as String? ?? '🧺',
    tint: _toColor(json['tint']),
    price: _toDouble(json['price']),
    unit: json['unit'] as String? ?? '',
    farm: json['farm'] as String? ?? '',
    category: json['category'] as String? ?? '',
    distanceKm: json['distance_km'] == null
        ? null
        : _toDouble(json['distance_km']),
    farmerId: json['farmer_id']?.toString(),
    deliveryFee: json['delivery_fee'] == null
        ? null
        : _toDouble(json['delivery_fee']),
    photo: json['photo'] as String?,
  );

  /// The same shape as the API, so a saved cart reads back with [fromJson].
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'emoji': emoji,
    'tint':
        '#${(tint.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
    'price': price,
    'unit': unit,
    'farm': farm,
    'category': category,
    'distance_km': distanceKm,
    'farmer_id': farmerId,
    'delivery_fee': deliveryFee,
    'photo': photo,
  };

  final String id;
  final String name;
  final String emoji;
  final Color tint;
  final double price;
  final String unit;
  final String farm;
  final String category;

  /// Not provided by the API yet; the badge is hidden when null.
  final double? distanceKm;

  final String? farmerId;

  /// What the farm charges to deliver it; null for pickup only or no fee.
  final double? deliveryFee;
  final String? photo;
}

/// Everything the farmer shared about one product (GET /products/{id}),
/// for the product detail screen.
class ProductDetail {
  const ProductDetail({
    required this.product,
    this.isAvailable = true,
    this.photos = const [],
    this.description,
    this.variety,
    this.origin,
    this.harvestedOn,
    this.stockQuantity,
    this.stockUnit,
    this.qualityGrade,
    this.productionMethod,
    this.isOrganic,
    this.chemicalFree,
    this.delivery = true,
    this.deliveryTime,
    this.deliveryAreas = const [],
    this.farmPickup = false,
    this.pickupLocation,
    this.farmProvince,
    this.storage,
    this.rating,
    this.reviewCount = 0,
    this.reviews = const [],
  });

  factory ProductDetail.fromJson(Map<String, dynamic> json) {
    final stock = json['stock'];
    String? text(String key) {
      final v = json[key];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    return ProductDetail(
      product: Product.fromJson(json),
      isAvailable: json['is_available'] as bool? ?? true,
      photos: [
        for (final url in json['photos'] as List? ?? const [])
          if (url is String && url.isNotEmpty) url,
      ],
      description: text('description'),
      variety: text('variety'),
      origin: text('origin'),
      harvestedOn: DateTime.tryParse('${json['harvested_on']}'),
      stockQuantity: stock is Map
          ? (stock['quantity'] as num?)?.toDouble()
          : null,
      stockUnit: stock is Map ? stock['unit'] as String? : null,
      qualityGrade: text('quality_grade'),
      productionMethod: text('production_method'),
      isOrganic: json['is_organic'] as bool?,
      chemicalFree: json['chemical_free'] as bool?,
      delivery: json['delivery'] as bool? ?? true,
      deliveryTime: text('delivery_time'),
      deliveryAreas: [
        for (final a in json['delivery_areas'] as List? ?? const [])
          if (a is String && a.isNotEmpty) a,
      ],
      farmPickup: json['farm_pickup'] as bool? ?? false,
      pickupLocation: text('pickup_location'),
      farmProvince: text('farm_province'),
      storage: text('storage'),
      rating: json['rating'] == null ? null : _toDouble(json['rating']),
      reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
      reviews: [
        for (final r in json['reviews'] as List? ?? const [])
          if (r is Map<String, dynamic>) ProductReview.fromJson(r),
      ],
    );
  }

  final Product product;
  final bool isAvailable;

  /// Photo URLs, main photo first; empty when the farmer added none.
  final List<String> photos;
  final String? description;
  final String? variety;

  /// "Oudong, Kampong Speu"
  final String? origin;
  final DateTime? harvestedOn;
  final double? stockQuantity;
  final String? stockUnit;

  /// "A", "B" or "C".
  final String? qualityGrade;

  /// traditional, organic, greenhouse, hydroponic or mixed.
  final String? productionMethod;
  final bool? isOrganic;
  final bool? chemicalFree;
  final bool delivery;
  final String? deliveryTime;
  final List<String> deliveryAreas;
  final bool farmPickup;
  final String? pickupLocation;
  final String? farmProvince;

  /// Not provided by the API yet, like [rating], [reviewCount] and
  /// [reviews]; the screen hides what is missing.
  final String? storage;

  /// Average stars out of 5; null before the first review.
  final double? rating;
  final int reviewCount;
  final List<ProductReview> reviews;

  bool get inStock =>
      isAvailable && (stockQuantity == null || stockQuantity! > 0);
}

/// One customer's review of a product.
class ProductReview {
  const ProductReview({
    required this.name,
    required this.rating,
    this.comment = '',
    this.createdAt,
  });

  factory ProductReview.fromJson(Map<String, dynamic> json) => ProductReview(
    name: json['name'] as String? ?? '',
    rating: _toDouble(json['rating']).round().clamp(0, 5),
    comment: json['comment'] as String? ?? '',
    createdAt: DateTime.tryParse('${json['created_at']}'),
  );

  final String name;

  /// Whole stars, 0 to 5.
  final int rating;
  final String comment;
  final DateTime? createdAt;
}

class Farmer {
  const Farmer({
    required this.id,
    required this.name,
    required this.province,
    required this.rating,
    required this.specialty,
    required this.emoji,
  });

  factory Farmer.fromJson(Map<String, dynamic> json) => Farmer(
    id: json['id'].toString(),
    name: json['name'] as String? ?? '',
    province: json['province'] as String? ?? '',
    rating: _toDouble(json['rating']),
    specialty: json['specialty'] as String? ?? '',
    emoji: json['emoji'] as String? ?? '🧑‍🌾',
  );

  final String id;
  final String name;
  final String province;
  final double rating;
  final String specialty;
  final String emoji;
}
