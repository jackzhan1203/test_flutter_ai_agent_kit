import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';

/// 商品列表的分頁回應。
///
/// 後端沒有外層 state / code 之類的包裝欄位，HTTP 200 即代表成功。
class PagedProducts {
  final List<Product> products;

  /// 符合條件的總筆數，用來判斷是否還有下一頁。
  final int total;
  final int skip;
  final int limit;

  const PagedProducts({
    required this.products,
    required this.total,
    required this.skip,
    required this.limit,
  });

  factory PagedProducts.fromJson(Map<String, dynamic> json) {
    return PagedProducts(
      products: (json['products'] as List? ?? [])
          .map((e) => Product.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: json['total'] as int,
      skip: json['skip'] as int,
      limit: json['limit'] as int,
    );
  }

  Map<String, dynamic> toJson() => {
        'products': products.map((e) => e.toJson()).toList(),
        'total': total,
        'skip': skip,
        'limit': limit,
      };

  PagedProducts copyWith({
    List<Product>? products,
    int? total,
    int? skip,
    int? limit,
  }) {
    return PagedProducts(
      products: products ?? this.products,
      total: total ?? this.total,
      skip: skip ?? this.skip,
      limit: limit ?? this.limit,
    );
  }
}
