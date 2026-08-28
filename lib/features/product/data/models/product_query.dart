/// 商品列表的查詢條件。
///
/// 關鍵字與分類**互斥** —— 後端沒有同時吃兩者的端點，
/// 因此設關鍵字會清掉分類、選分類會清掉關鍵字。互斥規則實作在
/// `ProductQueryNotifier`，此處只是承載結果的值物件。
///
/// 刻意不寫 `fromJson` / `toJson`：這不是後端回傳的資料，沒有 JSON 對應，
/// 寫了就是永不執行的死碼。專案禁的是 codegen，不是要求每個 class 都序列化。
///
/// **`==` / `hashCode` 必須存在** —— 它是 `productListProvider` 的 family key，
/// 少了值比較，每次 rebuild 都會產生新 key、建新 provider、無限重打 API。
class ProductQuery {
  /// 已 trim 的搜尋關鍵字；空字串代表沒有關鍵字。
  final String keyword;

  /// 分類 slug；`null` 代表「全部」。
  final String? categorySlug;

  const ProductQuery({this.keyword = '', this.categorySlug});

  bool get hasKeyword => keyword.isNotEmpty;

  ProductQuery copyWith({
    String? keyword,
    String? categorySlug,
    bool clearCategorySlug = false,
  }) {
    return ProductQuery(
      keyword: keyword ?? this.keyword,
      categorySlug:
          clearCategorySlug ? null : (categorySlug ?? this.categorySlug),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProductQuery &&
        other.keyword == keyword &&
        other.categorySlug == categorySlug;
  }

  @override
  int get hashCode => Object.hash(keyword, categorySlug);

  @override
  String toString() =>
      'ProductQuery(keyword: $keyword, categorySlug: $categorySlug)';
}
