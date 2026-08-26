import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/services/product_api_service.dart';

/// 每批載入的筆數。
const int _pageSize = 20;

/// 商品列表的狀態。
///
/// 首次載入的成功／失敗由 `AsyncValue` 表達；
/// 「載入更多」的進行中與失敗則放在這裡，才不會在追加失敗時把已載入的商品清掉。
class ProductListState {
  final List<Product> products;

  /// 後端回報的總筆數，用來判斷是否還有下一批。
  final int total;

  /// 是否正在載入下一批。
  final bool isLoadingMore;

  /// 載入更多失敗的訊息（繁體中文）；`null` 代表沒有失敗。
  final String? loadMoreErrorMessage;

  const ProductListState({
    required this.products,
    required this.total,
    this.isLoadingMore = false,
    this.loadMoreErrorMessage,
  });

  /// 是否還有未載入的商品。
  bool get hasMore => products.length < total;

  ProductListState copyWith({
    List<Product>? products,
    int? total,
    bool? isLoadingMore,
    String? loadMoreErrorMessage,
    bool clearLoadMoreErrorMessage = false,
  }) {
    return ProductListState(
      products: products ?? this.products,
      total: total ?? this.total,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreErrorMessage: clearLoadMoreErrorMessage
          ? null
          : (loadMoreErrorMessage ?? this.loadMoreErrorMessage),
    );
  }
}

/// 商品列表，支援分頁往下追加。
class ProductListNotifier extends AsyncNotifier<ProductListState> {
  CancelToken? _cancelToken;

  @override
  Future<ProductListState> build() async {
    final service = ref.read(productApiServiceProvider);

    final cancelToken = CancelToken();
    _cancelToken = cancelToken;
    ref.onDispose(cancelToken.cancel);

    final result = await service.getProducts(
      limit: _pageSize,
      skip: 0,
      cancelToken: cancelToken,
    );

    return result.fold(
      onSuccess: (paged) => ProductListState(
        products: paged.products,
        total: paged.total,
      ),
      onFailure: (message, code) => throw Exception(message),
    );
  }

  /// 載入下一批商品並追加到現有列表尾端。
  ///
  /// 已無更多資料、或前一批仍在載入時直接返回，不發送請求。
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null) return;
    if (!current.hasMore || current.isLoadingMore) return;

    state = AsyncValue.data(
      current.copyWith(isLoadingMore: true, clearLoadMoreErrorMessage: true),
    );

    final result = await ref.read(productApiServiceProvider).getProducts(
          limit: _pageSize,
          skip: current.products.length,
          cancelToken: _cancelToken,
        );

    // 請求途中頁面可能已離開，此時 provider 已釋放，不能再寫入狀態。
    if (!ref.mounted) return;

    result.fold(
      onSuccess: (paged) {
        state = AsyncValue.data(
          current.copyWith(
            products: [...current.products, ...paged.products],
            total: paged.total,
            isLoadingMore: false,
          ),
        );
      },
      onFailure: (message, code) {
        state = AsyncValue.data(
          current.copyWith(
            isLoadingMore: false,
            loadMoreErrorMessage: message,
          ),
        );
      },
    );
  }
}

final productListProvider =
    AsyncNotifierProvider.autoDispose<ProductListNotifier, ProductListState>(
  ProductListNotifier.new,
);
