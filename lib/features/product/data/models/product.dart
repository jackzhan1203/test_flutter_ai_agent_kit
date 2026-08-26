import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_dimensions.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_meta.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_review.dart';

/// 庫存狀態。
///
/// 後端目前只回三種值；未知值一律落到 [unknown]，避免後端新增狀態時解析失敗。
enum AvailabilityStatus { inStock, lowStock, outOfStock, unknown }

AvailabilityStatus _availabilityFrom(String? raw) => switch (raw) {
      'In Stock' => AvailabilityStatus.inStock,
      'Low Stock' => AvailabilityStatus.lowStock,
      'Out of Stock' => AvailabilityStatus.outOfStock,
      _ => AvailabilityStatus.unknown,
    };

String _availabilityTo(AvailabilityStatus status) => switch (status) {
      AvailabilityStatus.inStock => 'In Stock',
      AvailabilityStatus.lowStock => 'Low Stock',
      AvailabilityStatus.outOfStock => 'Out of Stock',
      AvailabilityStatus.unknown => '',
    };

/// 商品。
///
/// 列表與詳情共用同一份結構 —— 後端兩個端點回傳的商品物件欄位相同。
class Product {
  final int id;
  final String title;
  final String description;
  final String category;
  final double price;
  final double discountPercentage;
  final double rating;
  final int stock;
  final List<String> tags;
  final int weight;
  final ProductDimensions dimensions;
  final String warrantyInformation;
  final String shippingInformation;
  final AvailabilityStatus availabilityStatus;
  final String returnPolicy;
  final List<ProductReview> reviews;
  final ProductMeta meta;
  final List<String> images;
  final String thumbnail;

  /// 部分商品沒有此欄位，`null` 代表後端未提供品牌。
  final String? brand;

  const Product({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.price,
    required this.discountPercentage,
    required this.rating,
    required this.stock,
    required this.tags,
    required this.weight,
    required this.dimensions,
    required this.warrantyInformation,
    required this.shippingInformation,
    required this.availabilityStatus,
    required this.returnPolicy,
    required this.reviews,
    required this.meta,
    required this.images,
    required this.thumbnail,
    this.brand,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as int,
      title: json['title'] as String,
      description: json['description'] as String,
      category: json['category'] as String,
      // JSON 數字欄位可能是 int 或 double，統一轉成 double。
      price: (json['price'] as num).toDouble(),
      discountPercentage: (json['discountPercentage'] as num).toDouble(),
      rating: (json['rating'] as num).toDouble(),
      stock: json['stock'] as int,
      tags: (json['tags'] as List? ?? []).map((e) => e as String).toList(),
      weight: json['weight'] as int,
      dimensions: ProductDimensions.fromJson(
        json['dimensions'] as Map<String, dynamic>,
      ),
      warrantyInformation: json['warrantyInformation'] as String,
      shippingInformation: json['shippingInformation'] as String,
      availabilityStatus: _availabilityFrom(
        json['availabilityStatus'] as String?,
      ),
      returnPolicy: json['returnPolicy'] as String,
      reviews: (json['reviews'] as List? ?? [])
          .map((e) => ProductReview.fromJson(e as Map<String, dynamic>))
          .toList(),
      meta: ProductMeta.fromJson(json['meta'] as Map<String, dynamic>),
      images: (json['images'] as List? ?? []).map((e) => e as String).toList(),
      thumbnail: json['thumbnail'] as String,
      brand: json['brand'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'category': category,
        'price': price,
        'discountPercentage': discountPercentage,
        'rating': rating,
        'stock': stock,
        'tags': tags,
        'weight': weight,
        'dimensions': dimensions.toJson(),
        'warrantyInformation': warrantyInformation,
        'shippingInformation': shippingInformation,
        'availabilityStatus': _availabilityTo(availabilityStatus),
        'returnPolicy': returnPolicy,
        'reviews': reviews.map((e) => e.toJson()).toList(),
        'meta': meta.toJson(),
        'images': images,
        'thumbnail': thumbnail,
        'brand': brand,
      };

  /// 是否有折扣。
  bool get hasDiscount => discountPercentage > 0;

  /// 折扣後價格。無折扣時等於 [price]。
  ///
  /// 這是價格的換算結果（業務規則），不是顯示格式 —— 幣別符號與小數位仍由 UI 層決定。
  double get discountedPrice => price * (1 - discountPercentage / 100);

  Product copyWith({
    int? id,
    String? title,
    String? description,
    String? category,
    double? price,
    double? discountPercentage,
    double? rating,
    int? stock,
    List<String>? tags,
    int? weight,
    ProductDimensions? dimensions,
    String? warrantyInformation,
    String? shippingInformation,
    AvailabilityStatus? availabilityStatus,
    String? returnPolicy,
    List<ProductReview>? reviews,
    ProductMeta? meta,
    List<String>? images,
    String? thumbnail,
    String? brand,
  }) {
    return Product(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      price: price ?? this.price,
      discountPercentage: discountPercentage ?? this.discountPercentage,
      rating: rating ?? this.rating,
      stock: stock ?? this.stock,
      tags: tags ?? this.tags,
      weight: weight ?? this.weight,
      dimensions: dimensions ?? this.dimensions,
      warrantyInformation: warrantyInformation ?? this.warrantyInformation,
      shippingInformation: shippingInformation ?? this.shippingInformation,
      availabilityStatus: availabilityStatus ?? this.availabilityStatus,
      returnPolicy: returnPolicy ?? this.returnPolicy,
      reviews: reviews ?? this.reviews,
      meta: meta ?? this.meta,
      images: images ?? this.images,
      thumbnail: thumbnail ?? this.thumbnail,
      brand: brand ?? this.brand,
    );
  }
}
