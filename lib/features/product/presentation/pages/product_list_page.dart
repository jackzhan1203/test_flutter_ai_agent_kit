import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_query.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_category_list_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_list_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_query_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_category_chip_bar.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_error_view.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_grid_card.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_list_tile.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_search_bar.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_skeleton.dart';
import 'package:test_flutter_ai_agent_kit/router/router.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

/// 商品列表頁。搜尋、分類、兩種版面切換，捲動接近底部時自動載入下一批。
class ProductListPage extends ConsumerStatefulWidget {
  const ProductListPage({super.key});

  @override
  ConsumerState<ProductListPage> createState() => _ProductListPageState();
}

class _ProductListPageState extends ConsumerState<ProductListPage> {
  /// 距離底部多少像素就開始載入下一批。
  static const double _loadMoreOffset = 300;

  final ScrollController _scrollController = ScrollController();

  /// 搜尋框的文字。只影響這一頁的呈現、離開頁面不需保留，因此放本地 state；
  /// 「查詢條件」本身才歸 `productQueryProvider`。這條界線要畫清楚。
  final TextEditingController _searchController = TextEditingController();

  /// 版面切換。只影響這個 widget 的呈現、不影響查詢參數，不必建 provider。
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// 接近底部就請 provider 載入下一批；
  /// 是否真的要發請求（有沒有更多、是否正在載入）由 provider 判斷。
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - _loadMoreOffset) {
      final query = ref.read(productQueryProvider);
      ref.read(productListProvider(query).notifier).loadMore();
    }
  }

  /// 下拉刷新：丟棄現有狀態重取第一頁，並等新資料回來才收起指示器。
  Future<void> _refresh() async {
    final query = ref.read(productQueryProvider);
    ref.invalidate(productListProvider(query));
    try {
      await ref.read(productListProvider(query).future);
    } on Exception {
      // 失敗訊息由錯誤分支顯示，這裡不需額外處理。
      return;
    }
  }

  /// 兩種版面的 maxScrollExtent 差很多，不歸零會把使用者丟到不相干的位置，
  /// 甚至觸發非預期的載入更多。
  void _toggleLayout() {
    setState(() => _isGridView = !_isGridView);

    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  /// 收起鍵盤並取消搜尋框的 focus。
  ///
  /// 點在任何「不是搜尋框、也不是按鈕」的地方都會走到這裡 ——
  /// 掛在最外層的 `GestureDetector` 上。手勢競技場中較深的
  /// `InkWell` / `TextField` 會先勝出，所以不會搶掉卡片與 chip 的點擊。
  void _dismissKeyboard() => FocusScope.of(context).unfocus();

  /// 選分類。provider 清得掉查詢條件，但**清不掉 `TextEditingController`
  /// 裡的文字**（provider 不得碰 UI 物件），所以這裡自己清。
  void _selectCategory(String? slug) {
    _dismissKeyboard();
    _searchController.clear();
    ref.read(productQueryProvider.notifier).selectCategory(slug);
  }

  void _clearSearch() {
    _dismissKeyboard();
    _searchController.clear();
    ref.read(productQueryProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    // 條件獨立於資料 —— 商品載入失敗時這裡照樣拿得到，搜尋框與 chip 不會消失。
    final query = ref.watch(productQueryProvider);
    // 條件變就是換一個 provider，狀態是乾淨的 loading，畫面自動顯示骨架。
    final listAsync = ref.watch(productListProvider(query));
    // 與商品列表平行、互不影響，分類掛掉商品照常顯示。
    final categoriesAsync = ref.watch(productCategoryListProvider);
    // 徽章只看件數，購物車內容變動不會讓整個列表重建。
    final cartCount = ref.watch(cartItemCountProvider);

    // 包一層 GestureDetector：點搜尋框以外的地方就收起鍵盤。
    // 預設的 deferToChild 行為只會在沒有更深層的手勢接手時觸發，
    // 所以商品卡、分類 chip、AppBar 按鈕的點擊都不受影響。
    return GestureDetector(
      onTap: _dismissKeyboard,
      child: Scaffold(
        backgroundColor: AppColors.appBackground,
        appBar: AppBar(
          // 搜尋框要吃滿 leading 到 actions 之間的寬度，只留一點邊距。
          titleSpacing: 12,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.appBarGradientStart,
                  AppColors.appBarGradientEnd,
                ],
              ),
            ),
          ),
          title: ProductSearchBar(
            controller: _searchController,
            // debounce 已內建在 provider，這裡不要再包一層 Timer。
            onChanged: (value) =>
                ref.read(productQueryProvider.notifier).setKeyword(value),
            onSubmitted: (value) =>
                ref.read(productQueryProvider.notifier).submitKeyword(value),
            onClear: _clearSearch,
          ),
          actions: [
            IconButton(
              onPressed: _toggleLayout,
              tooltip: _isGridView ? '切換為單欄列表' : '切換為兩欄檢視',
              icon: Icon(
                _isGridView
                    ? Icons.view_list_outlined
                    : Icons.grid_view_outlined,
              ),
            ),
            IconButton(
              onPressed: () => context.push(AppRouter.cart),
              tooltip: '購物車',
              icon: Badge.count(
                count: cartCount,
                // 0 件時不該有一個顯示「0」的紅點。
                isLabelVisible: cartCount > 0,
                backgroundColor: AppColors.promotion,
                child: const Icon(Icons.shopping_cart_outlined),
              ),
            ),
          ],
          bottom: ProductCategoryChipBar(
            categoriesAsync: categoriesAsync,
            selectedSlug: query.categorySlug,
            onSelected: _selectCategory,
            onRetry: () => ref.invalidate(productCategoryListProvider),
          ),
        ),
        body: listAsync.when(
          // 骨架要跟著目前的版面走，否則單欄模式的 loading 會長成兩欄。
          loading: () => _isGridView
              ? const ProductGridSkeleton()
              : const ProductListSkeleton(),
          error: (error, _) => ProductErrorView(
            error: error,
            onRetry: () => ref.invalidate(productListProvider(query)),
          ),
          data: (state) => RefreshIndicator(
            onRefresh: _refresh,
            child: _ProductListView(
              state: state,
              query: query,
              isGridView: _isGridView,
              scrollController: _scrollController,
              onRetryLoadMore: () =>
                  ref.read(productListProvider(query).notifier).loadMore(),
            ),
          ),
        ),
      ),
    );
  }
}

/// 商品清單本體。兩欄 Grid 或單欄列表，最後接頁尾狀態列。
class _ProductListView extends StatelessWidget {
  final ProductListState state;
  final ProductQuery query;
  final bool isGridView;
  final ScrollController scrollController;
  final VoidCallback onRetryLoadMore;

  const _ProductListView({
    required this.state,
    required this.query,
    required this.isGridView,
    required this.scrollController,
    required this.onRetryLoadMore,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 兩欄：扣掉左右 padding 與中間一道間距，共三個 spacing。
        final itemWidth =
            (constraints.maxWidth - kProductGridSpacing * 3) / 2;

        return CustomScrollView(
          controller: scrollController,
          // 內容不滿一屏時預設不可捲動，下拉刷新會失效，必須顯式指定。
          physics: const AlwaysScrollableScrollPhysics(),
          // 開始滑動商品就收起鍵盤 —— 使用者此時已經在看結果而不是在打字。
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (state.products.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyView(query: query),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.all(kProductGridSpacing),
                sliver: isGridView
                    ? _ProductGridSliver(
                        products: state.products,
                        itemWidth: itemWidth,
                      )
                    : _ProductListSliver(products: state.products),
              ),
              SliverToBoxAdapter(
                child: _ListFooter(state: state, onRetry: onRetryLoadMore),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// 兩欄 Grid。
///
/// 用 `mainAxisExtent`（正方形圖高 + 固定文字區高）而不是 `childAspectRatio` ——
/// 比例會讓文字區隨卡片寬等比縮放，但字級是固定的，窄螢幕必然 overflow。
class _ProductGridSliver extends StatelessWidget {
  final List<Product> products;
  final double itemWidth;

  const _ProductGridSliver({required this.products, required this.itemWidth});

  @override
  Widget build(BuildContext context) {
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: kProductGridSpacing,
        mainAxisSpacing: kProductGridSpacing,
        mainAxisExtent: itemWidth + kProductGridInfoHeight,
      ),
      delegate: SliverChildBuilderDelegate(
        childCount: products.length,
        (context, index) {
          final product = products[index];
          return ProductGridCard(
            product: product,
            onTap: () =>
                context.push(AppRouter.productDetailLocation(product.id)),
          );
        },
      ),
    );
  }
}

/// 單欄橫式列表。
class _ProductListSliver extends StatelessWidget {
  final List<Product> products;

  const _ProductListSliver({required this.products});

  @override
  Widget build(BuildContext context) {
    return SliverList.separated(
      itemCount: products.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final product = products[index];
        return ProductListTile(
          product: product,
          onTap: () =>
              context.push(AppRouter.productDetailLocation(product.id)),
        );
      },
    );
  }
}

/// 沒有符合條件的商品。訊息隨查詢條件變化，讓使用者知道是搜不到還是真的沒有。
class _EmptyView extends StatelessWidget {
  final ProductQuery query;

  const _EmptyView({required this.query});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.search_off,
              size: 48,
              color: AppColors.textDisabled,
            ),
            const SizedBox(height: 16),
            Text(
              _message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _message {
    if (query.hasKeyword) return '找不到符合「${query.keyword}」的商品';
    if (query.categorySlug != null) return '這個分類目前沒有商品';
    return '目前沒有商品';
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
