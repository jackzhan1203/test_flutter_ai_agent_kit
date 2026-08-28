import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_query.dart';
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

/// 依查詢條件取得的商品列表，支援分頁往下追加。
///
/// 查詢條件是 family 參數而不是 `ref.watch` 進來的依賴 —— 這是刻意的：
/// 條件一變就是**不同的 provider**，會建立全新的 Notifier 實例
/// （[_cancelToken] 為 null、狀態是乾淨的 loading），舊實例失去監聽後
/// autoDispose，進行中的 [loadMore] 被 `ref.mounted` 檔住。
/// 若改成在 `build()` 內 watch 條件，rebuild 只重跑 `build()`、Notifier 是同一個，
/// 舊條件的請求會把結果寫回新條件的狀態。
class ProductListNotifier extends AsyncNotifier<ProductListState> {
  ProductListNotifier(this.query);

  /// 本實例固定的查詢條件，由 family 參數帶入。
  final ProductQuery query;

  CancelToken? _cancelToken;

  @override
  Future<ProductListState> build() async {
    final service = ref.read(productApiServiceProvider);

    final cancelToken = CancelToken();
    _cancelToken = cancelToken;
    ref.onDispose(cancelToken.cancel);

    final result = await service.getProducts(
      query: query,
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
    // 下拉刷新期間 state.value 仍是舊資料，不檔住會用舊筆數算出錯誤的 skip。
    if (state.isLoading) return;

    final current = state.value;
    if (current == null) return;
    if (!current.hasMore || current.isLoadingMore) return;

    // 記下本次請求用的 token，回來時要用它判斷自己有沒有過期。
    final cancelToken = _cancelToken;

    state = AsyncValue.data(
      current.copyWith(isLoadingMore: true, clearLoadMoreErrorMessage: true),
    );

    final result = await ref.read(productApiServiceProvider).getProducts(
          query: query,
          limit: _pageSize,
          skip: current.products.length,
          cancelToken: cancelToken,
        );

    // 頁面可能已離開（provider 已釋放），或期間被刷新重載 ——
    // 後者會在 build() 換上新的 token，此時這一份結果已過期，不能寫回狀態。
    if (!ref.mounted || !identical(cancelToken, _cancelToken)) return;

    result.fold(
      onSuccess: (paged) {
        state = AsyncValue.data(
          current.copyWith(
            products: [...current.products, ...paged.products],
            total: paged.total,
            isLoadingMore: false,
            // [current] 是請求送出前擷取的狀態，若上一次追加失敗過，
            // 它身上還帶著那則錯誤訊息 —— 不清掉的話，重試成功後
            // 商品是接上了，錯誤訊息卻還掛在清單尾端。
            clearLoadMoreErrorMessage: true,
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

/// 依查詢條件分別快取，離開頁面即釋放。
final productListProvider = AsyncNotifierProvider.autoDispose
    .family<ProductListNotifier, ProductListState, ProductQuery>(
  ProductListNotifier.new,
);
