import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/core/exceptions/exceptions.dart';
import 'package:test_flutter_ai_agent_kit/core/network/api_client.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/paged_products.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';

/// 商品資料層。
///
/// 後端不使用外殼包裝，HTTP 200 即代表成功，因此不檢查 state 欄位。
class ProductApiService {
  final ApiClient _apiClient;

  ProductApiService(this._apiClient);

  /// 取得一批商品，用 [skip] 與 [limit] 分頁。
  Future<Result<PagedProducts>> getProducts({
    required int limit,
    required int skip,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.get(
        '/products',
        query: {'limit': limit, 'skip': skip},
        cancelToken: cancelToken,
      );

      final paged = PagedProducts.fromJson(
        response.data as Map<String, dynamic>,
      );

      return Success(paged);
    } on AppException catch (e) {
      return Failure(message: e.message, code: e.code);
    } catch (e) {
      return Failure(message: '取得商品列表失敗');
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
