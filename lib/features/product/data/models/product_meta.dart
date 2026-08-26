/// 商品的後台中介資料。
class ProductMeta {
  final DateTime createdAt;
  final DateTime updatedAt;
  final String barcode;

  const ProductMeta({
    required this.createdAt,
    required this.updatedAt,
    required this.barcode,
  });

  factory ProductMeta.fromJson(Map<String, dynamic> json) {
    return ProductMeta(
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      barcode: json['barcode'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'barcode': barcode,
      };

  ProductMeta copyWith({
    DateTime? createdAt,
    DateTime? updatedAt,
    String? barcode,
  }) {
    return ProductMeta(
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      barcode: barcode ?? this.barcode,
    );
  }
}
