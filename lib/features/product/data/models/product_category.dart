/// 商品分類。
///
/// 後端 `GET /products/categories` 回的是**裸 JSON 陣列**，
/// 展開陣列的責任在資料層，本 model 只負責解析單一元素。
/// [name] 是後端給的英文名，顯示用的中文對照見 `product_category_label.dart`。
class ProductCategory {
  final String slug;
  final String name;
  final String url;

  const ProductCategory({
    required this.slug,
    required this.name,
    required this.url,
  });

  factory ProductCategory.fromJson(Map<String, dynamic> json) {
    return ProductCategory(
      slug: json['slug'] as String,
      name: json['name'] as String,
      url: json['url'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
        'slug': slug,
        'name': name,
        'url': url,
      };

  ProductCategory copyWith({
    String? slug,
    String? name,
    String? url,
  }) {
    return ProductCategory(
      slug: slug ?? this.slug,
      name: name ?? this.name,
      url: url ?? this.url,
    );
  }
}
