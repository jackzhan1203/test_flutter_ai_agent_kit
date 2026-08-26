import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_list_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_error_view.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_list_tile.dart';
import 'package:test_flutter_ai_agent_kit/router/router.dart';

/// 商品列表頁。捲動接近底部時自動載入下一批。
class ProductListPage extends ConsumerStatefulWidget {
  const ProductListPage({super.key});

  @override
  ConsumerState<ProductListPage> createState() => _ProductListPageState();
}

class _ProductListPageState extends ConsumerState<ProductListPage> {
  /// 距離底部多少像素就開始載入下一批。
  static const double _loadMoreOffset = 300;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  /// 接近底部就請 provider 載入下一批；
  /// 是否真的要發請求（有沒有更多、是否正在載入）由 provider 判斷。
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - _loadMoreOffset) {
      ref.read(productListProvider.notifier).loadMore();
    }
  }

  /// 下拉刷新：丟棄現有狀態重取第一頁，並等新資料回來才收起指示器。
  Future<void> _refresh() async {
    ref.invalidate(productListProvider);
    try {
      await ref.read(productListProvider.future);
    } on Exception {
      // 失敗訊息由錯誤分支顯示，這裡不需額外處理。
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final listAsync = ref.watch(productListProvider);

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(title: const Text('商品')),
      body: listAsync.when(
        loading: () => const _LoadingView(),
        error: (error, _) => ProductErrorView(
          error: error,
          onRetry: () => ref.invalidate(productListProvider),
        ),
        data: (state) => RefreshIndicator(
          onRefresh: _refresh,
          child: _ProductListView(
            state: state,
            scrollController: _scrollController,
            onRetryLoadMore: () =>
                ref.read(productListProvider.notifier).loadMore(),
          ),
        ),
      ),
    );
  }
}

/// 首次載入中的畫面。
class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text(
            '載入中…',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// 商品清單本體。最後一項固定是頁尾狀態列。
class _ProductListView extends StatelessWidget {
  final ProductListState state;
  final ScrollController scrollController;
  final VoidCallback onRetryLoadMore;

  const _ProductListView({
    required this.state,
    required this.scrollController,
    required this.onRetryLoadMore,
  });

  @override
  Widget build(BuildContext context) {
    if (state.products.isEmpty) {
      // 仍使用可捲動的容器，才能繼續下拉刷新。
      return ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(32),
        children: const [
          Center(
            child: Text(
              '目前沒有商品',
              style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: state.products.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == state.products.length) {
          return _ListFooter(state: state, onRetry: onRetryLoadMore);
        }

        final product = state.products[index];
        return ProductListTile(
          product: product,
          onTap: () =>
              context.push(AppRouter.productDetailLocation(product.id)),
        );
      },
    );
  }
}

/// 頁尾：載入更多的進行中／失敗重試／已全部載完。
class _ListFooter extends StatelessWidget {
  final ProductListState state;
  final VoidCallback onRetry;

  const _ListFooter({required this.state, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final errorMessage = state.loadMoreErrorMessage;

    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Text(
              errorMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: onRetry, child: const Text('重試')),
          ],
        ),
      );
    }

    if (!state.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text(
            '已顯示全部 ${state.total} 項商品',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
