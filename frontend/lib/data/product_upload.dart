/// Choices and data for the farmer "Upload product" form. Values match the
/// backend's StoreFarmerProductRequest.
library;

import 'dart:typed_data';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "18 Dec 2026"
String formatDay(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// The label for [value] in [options], or null.
String? optionLabel(List<Option> options, String? value) =>
    options.where((o) => o.value == value).firstOrNull?.label;

/// A value the API stores, with the text the app shows for it.
class Option {
  const Option(this.value, this.label);
  final String value;
  final String label;
}

abstract final class ProductOptions {
  static const units = [
    Option('kg', 'kg'),
    Option('100 g', '100 g'),
    Option('bunch', 'bunch'),
    Option('piece', 'piece'),
    Option('box', 'box'),
    Option('sack', 'sack'),
  ];

  static const availability = [
    Option('available', 'Available'),
    Option('limited', 'Limited stock'),
    Option('out_of_stock', 'Out of stock'),
    Option('seasonal', 'Seasonal'),
  ];

  static const productionMethods = [
    Option('traditional', 'Traditional farming'),
    Option('organic', 'Organic farming'),
    Option('greenhouse', 'Greenhouse'),
    Option('hydroponic', 'Hydroponic'),
    Option('mixed', 'Mixed methods'),
  ];

  static const grades = [
    Option('A', 'Grade A'),
    Option('B', 'Grade B'),
    Option('C', 'Grade C'),
  ];

  /// Cambodia's 25 provinces (Phnom Penh included).
  static const provinces = [
    'Banteay Meanchey', 'Battambang', 'Kampong Cham', 'Kampong Chhnang', //
    'Kampong Speu', 'Kampong Thom', 'Kampot', 'Kandal', 'Kep', 'Koh Kong',
    'Kratie', 'Mondulkiri', 'Oddar Meanchey', 'Pailin', 'Phnom Penh',
    'Preah Sihanouk', 'Preah Vihear', 'Prey Veng', 'Pursat', 'Ratanakiri',
    'Siem Reap', 'Stung Treng', 'Svay Rieng', 'Takeo', 'Tbong Khmum',
  ];

  static const maxPhotos = 6;
}

enum PublishChoice {
  now('published', 'Publish now'),
  draft('draft', 'Save as draft'),
  schedule('scheduled', 'Schedule');

  const PublishChoice(this.status, this.label);

  /// The API's `status` value.
  final String status;
  final String label;
}

/// A picked photo, kept as bytes so it works on web as well as phones.
class PickedPhoto {
  const PickedPhoto({required this.bytes, required this.name});
  final Uint8List bytes;
  final String name;
}

/// Everything the form sends. Empty strings are left out of the request.
class NewProduct {
  NewProduct({
    required this.status,
    required this.name,
    this.publishAt,
    this.category,
    this.description = '',
    this.variety = '',
    this.province,
    this.district = '',
    this.commune = '',
    this.village = '',
    this.photos = const [],
    this.price = '',
    this.unit,
    this.minOrder = '',
    this.wholesalePrice = '',
    this.bulkDiscount = '',
    this.stockQuantity = '',
    this.stockUnit,
    this.lowStockAlert = '',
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
    this.deliveryFee = '',
    this.deliveryTime = '',
    this.pickupLocation = '',
    this.contactPhone = '',
  });

  final String status;
  final DateTime? publishAt;
  final String name;
  final String? category;
  final String description;
  final String variety;
  final String? province;
  final String district;
  final String commune;
  final String village;
  final List<PickedPhoto> photos;
  final String price;
  final String? unit;
  final String minOrder;
  final String wholesalePrice;
  final String bulkDiscount;
  final String stockQuantity;
  final String? stockUnit;
  final String lowStockAlert;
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
  final String deliveryFee;
  final String deliveryTime;
  final String pickupLocation;
  final String contactPhone;

  /// Form fields for the multipart request (photos are added separately).
  Map<String, String> toFields() {
    String date(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    final fields = <String, String?>{
      'status': status,
      'publish_at': publishAt?.toUtc().toIso8601String(),
      'name': name,
      'category': category,
      'description': description,
      'variety': variety,
      'province': province,
      'district': district,
      'commune': commune,
      'village': village,
      'price': price,
      'unit': unit,
      'min_order': minOrder,
      'wholesale_price': wholesalePrice,
      'bulk_discount': bulkDiscount,
      'stock_quantity': stockQuantity,
      'stock_unit': stockUnit,
      'low_stock_alert': lowStockAlert,
      'harvested_on': harvestedOn == null ? null : date(harvestedOn!),
      'next_harvest_on': nextHarvestOn == null ? null : date(nextHarvestOn!),
      'availability': availability,
      'is_organic': isOrganic == null ? null : (isOrganic! ? '1' : '0'),
      'chemical_free': chemicalFree == null
          ? null
          : (chemicalFree! ? '1' : '0'),
      'production_method': productionMethod,
      'quality_grade': qualityGrade,
      'farm_pickup': farmPickup ? '1' : '0',
      'delivery': delivery ? '1' : '0',
      'delivery_fee': delivery ? deliveryFee : null,
      'delivery_time': delivery ? deliveryTime : null,
      'pickup_location': farmPickup ? pickupLocation : null,
      'contact_phone': contactPhone,
      for (final (i, area) in (delivery ? deliveryAreas : const []).indexed)
        'delivery_areas[$i]': area,
    };
    return {
      for (final e in fields.entries)
        if (e.value != null && e.value!.trim().isNotEmpty)
          e.key: e.value!.trim(),
    };
  }
}
