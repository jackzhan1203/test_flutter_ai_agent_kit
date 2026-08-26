import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/services/product_api_service.dart';

/// 單一商品詳情。
///
/// 依規格必須重新向 API 取得，不沿用列表已有的資料。
class ProductDetailNotifier extends AsyncNotifier<Product> {
  ProductDetailNotifier(this.productId);

  /// 要查詢的商品 id，由 family 參數帶入。
  final int productId;

  @override
  Future<Product> build() async {
    final service = ref.read(productApiServiceProvider);

    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);

    final result = await service.getProduct(
      productId,
      cancelToken: cancelToken,
    );

    return result.fold(
      onSuccess: (product) => product,
      onFailure: (message, code) => throw Exception(message),
    );
  }
}

/// 依商品 id 分別快取，離開頁面即釋放。
final productDetailProvider = AsyncNotifierProvider.autoDispose
    .family<ProductDetailNotifier, Product, int>(ProductDetailNotifier.new);
