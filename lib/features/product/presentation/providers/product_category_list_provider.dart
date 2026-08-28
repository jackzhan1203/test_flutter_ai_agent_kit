import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_category.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/services/product_api_service.dart';

/// 全部商品分類。
///
/// 與 `productListProvider` 是**平行的兄弟**，兩者互不依賴 ——
/// 分類載入失敗時商品列表照常運作，已選分類存的只是一個 slug 字串。
///
/// 失敗一律讓 `AsyncValue` 進入 error 狀態，**不吞成空清單** ——
/// 那會把「載入失敗」偽裝成「這個 App 沒有分類」。
class ProductCategoryListNotifier extends AsyncNotifier<List<ProductCategory>> {
  @override
  Future<List<ProductCategory>> build() async {
    final service = ref.read(productApiServiceProvider);

    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);

    final result = await service.getCategories(cancelToken: cancelToken);

    return result.fold(
      onSuccess: (categories) => categories,
      onFailure: (message, code) => throw Exception(message),
    );
  }
}

final productCategoryListProvider = AsyncNotifierProvider.autoDispose<
    ProductCategoryListNotifier, List<ProductCategory>>(
  ProductCategoryListNotifier.new,
);
