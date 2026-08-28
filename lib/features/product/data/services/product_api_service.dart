import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/core/exceptions/exceptions.dart';
import 'package:test_flutter_ai_agent_kit/core/network/api_client.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/paged_products.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_category.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_query.dart';

/// 依查詢條件決定要打哪一個端點。
///
/// 關鍵字優先於分類 —— 兩者互斥，正常情況不會同時有值，
/// 這裡的優先序只是防禦性的兜底。
String _pathOf(ProductQuery query) {
  if (query.hasKeyword) return '/products/search';

  final slug = query.categorySlug;
  if (slug != null) return '/products/category/$slug';

  return '/products';
}

/// 兜底錯誤訊息（繁體中文），依查詢條件描述使用者剛才在做什麼。
String _fallbackMessageOf(ProductQuery query) {
  if (query.hasKeyword) return '搜尋商品失敗';
  if (query.categorySlug != null) return '取得分類商品失敗';
  return '取得商品列表失敗';
}

/// 商品資料層。
///
/// 後端不使用外殼包裝，HTTP 200 即代表成功，因此不檢查 state 欄位。
class ProductApiService {
  final ApiClient _apiClient;

  ProductApiService(this._apiClient);

  /// 依查詢條件取得一批商品，用 [skip] 與 [limit] 分頁。
  ///
  /// 全部／關鍵字搜尋／分類篩選是三個不同端點，但回傳結構完全相同
  /// （`{products, total, skip, limit}`），因此收斂成同一個方法，
  /// 解析與錯誤處理只有一份。
  Future<Result<PagedProducts>> getProducts({
    required ProductQuery query,
    required int limit,
    required int skip,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.get(
        _pathOf(query),
        query: {
          'limit': limit,
          'skip': skip,
          if (query.hasKeyword) 'q': query.keyword,
        },
        cancelToken: cancelToken,
      );

      final paged = PagedProducts.fromJson(
        response.data as Map<String, dynamic>,
      );

      return Success(paged);
    } on AppException catch (e) {
      return Failure(message: e.message, code: e.code);
    } catch (e) {
      return Failure(message: _fallbackMessageOf(query));
    }
  }

  /// 取得全部商品分類。
  ///
  /// 此端點回的是裸 JSON 陣列（沒有外層 key），因此在這裡展開。
  Future<Result<List<ProductCategory>>> getCategories({
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.get(
        '/products/categories',
        cancelToken: cancelToken,
      );

      final list = (response.data as List? ?? [])
          .map((e) => ProductCategory.fromJson(e as Map<String, dynamic>))
          .toList();

      return Success(list);
    } on AppException catch (e) {
      return Failure(message: e.message, code: e.code);
    } catch (e) {
      return Failure(message: '取得商品分類失敗');
    }
  }

  /// 取得單一商品的完整資料（含評論）。
  ///
  /// 查無此商品時後端回 404，[ApiClient] 已將其轉為「找不到資料」。
  Future<Result<Product>> getProduct(
    int id, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.get(
        '/products/$id',
        cancelToken: cancelToken,
      );

      final product = Product.fromJson(response.data as Map<String, dynamic>);

      return Success(product);
    } on AppException catch (e) {
      return Failure(message: e.message, code: e.code);
    } catch (e) {
      return Failure(message: '取得商品資料失敗');
    }
  }
}

final productApiServiceProvider = Provider<ProductApiService>((ref) {
  return ProductApiService(ref.read(apiClientProvider));
});
