import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/core/network/api_client.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_theme.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/pages/product_detail_page.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_detail_action_bar.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_grid_card.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_list_tile.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_search_bar.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_skeleton.dart';
import 'package:test_flutter_ai_agent_kit/main.dart';

/// 產生一筆商品假資料。
///
/// 預設值刻意**沒有 brand**，用來確認缺欄位時不會崩潰也不會顯示 null；
/// 各具名參數對應計畫裡要驗的邊界狀況。
Map<String, dynamic> _product({
  String title = '測試商品',
  double price = 9.99,
  double discountPercentage = 10.48,
  String availabilityStatus = 'In Stock',
  List<String> images = const ['https://example.com/1.webp'],
}) {
  return {
    'id': 1,
    'title': title,
    'description': '測試用的商品描述',
    'category': 'beauty',
    'price': price,
    'discountPercentage': discountPercentage,
    'rating': 2.56,
    'stock': 99,
    'tags': const ['beauty'],
    'weight': 4,
    'dimensions': const {'width': 15.14, 'height': 13.08, 'depth': 22.99},
    'warrantyInformation': '1 week warranty',
    'shippingInformation': 'Ships in 3-5 business days',
    'availabilityStatus': availabilityStatus,
    'returnPolicy': 'No return policy',
    'reviews': const [
      {
        'rating': 3,
        'comment': '不推薦',
        'date': '2025-04-30T09:41:02.053Z',
        'reviewerName': '王小明',
        'reviewerEmail': 'test@example.com',
      },
    ],
    'meta': const {
      'createdAt': '2025-04-30T09:41:02.053Z',
      'updatedAt': '2025-04-30T09:41:02.053Z',
      'barcode': '5784719087687',
    },
    'images': images,
    'thumbnail': 'https://example.com/thumbnail.webp',
  };
}

/// 分類端點回的是**裸陣列**（沒有外層 key），與真實後端一致。
const List<Map<String, dynamic>> _categoriesJson = [
  {
    'slug': 'beauty',
    'name': 'Beauty',
    'url': 'https://stub.local/products/category/beauty',
  },
  {
    'slug': 'tops',
    'name': 'Tops',
    'url': 'https://stub.local/products/category/tops',
  },
];

const String _categoriesPath = '/products/categories';
const String _searchPath = '/products/search';

/// 是否為「取一批商品」的端點。列表、搜尋、分類三者回傳結構完全相同。
bool _isProductListPath(String path) {
  return path == '/products' ||
      path == _searchPath ||
      path.startsWith('/products/category/');
}

/// 以攔截器依路徑回應固定資料，測試不對外連線。
///
/// - [product]：要回傳的商品，預設為 [_product] 的預設值。
/// - [emptySearchResults]：搜尋端點回空清單，用來驗「找不到商品」的文案。
/// - [requestedPaths]：傳入時會把商品請求的路徑依序記下來，
///   用來驗證「條件變了到底打哪個端點」。
/// - [responseDelay]：延遲回應，讓 loading 狀態在測試中觀察得到。
ApiClient _stubApiClient({
  Map<String, dynamic>? product,
  bool emptySearchResults = false,
  List<String>? requestedPaths,
  Duration responseDelay = Duration.zero,
}) {
  final productJson = product ?? _product();
  final client = ApiClient(baseUrl: 'https://stub.local');

  Object dataFor(String path) {
    if (path == _categoriesPath) return _categoriesJson;

    if (_isProductListPath(path)) {
      final isEmpty = emptySearchResults && path == _searchPath;
      return {
        'products': isEmpty ? const [] : [productJson],
        'total': isEmpty ? 0 : 1,
        'skip': 0,
        'limit': 20,
      };
    }

    return productJson;
  }

  client.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        if (requestedPaths != null && _isProductListPath(options.path)) {
          requestedPaths.add(options.path);
        }

        if (responseDelay > Duration.zero) {
          await Future<void>.delayed(responseDelay);
        }

        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: dataFor(options.path),
          ),
        );
      },
    ),
  );

  return client;
}

/// 以攔截器模擬後端回 404。
ApiClient _notFoundApiClient() {
  final client = ApiClient(baseUrl: 'https://stub.local');

  client.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<Map<String, dynamic>>(
            requestOptions: options,
            statusCode: 404,
            data: const {'message': "Product with id '999' not found"},
          ),
        ),
      ),
    ),
  );

  return client;
}

/// 掛整個 App（含路由），用來測列表頁與頁面間導航。
Widget _hostApp(ApiClient apiClient) {
  return ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(apiClient)],
    child: const App(),
  );
}

/// 包一層 MaterialApp，讓被測頁面能單獨掛載。
///
/// 一併掛上 `lockTextScale`，與 `main.dart` 的實際環境一致。
Widget _hostPage({required ApiClient apiClient, required Widget page}) {
  return ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(apiClient)],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      builder: AppTheme.lockTextScale,
      home: page,
    ),
  );
}

/// 指定測試視窗尺寸。
///
/// 預設的 800×600 是平板橫向，詳情頁的正方形商品圖（高度等於螢幕寬）
/// 會直接吃掉整個 viewport，下方區塊根本不會被建出來。
void _useSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 一般手機尺寸。
void _useMobileSurface(WidgetTester tester) =>
    _useSurface(tester, const Size(390, 844));

/// iPhone SE。Grid 卡寬只有 148，是版面最吃緊的情況。
void _useSmallSurface(WidgetTester tester) =>
    _useSurface(tester, const Size(320, 568));

/// 取出分類 chip 的文字樣式，用來判斷它有沒有亮著。
TextStyle? _chipStyle(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style;

/// 搜尋框目前是否有 focus（有 focus 才會叫出鍵盤）。
bool _searchHasFocus(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

/// 等 debounce（400ms）觸發並讓後續的請求與重建都跑完。
Future<void> _settleAfterDebounce(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

void main() {
  group('商品列表頁', () {
    testWidgets('顯示搜尋框、中文分類與商品內容，點擊可進入詳情頁',
        (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(_hostApp(_stubApiClient()));
      await tester.pumpAndSettle();

      // AppBar 的 title 是搜尋框，不再是純文字標題。
      expect(find.byType(ProductSearchBar), findsOneWidget);
      expect(find.text('測試商品'), findsOneWidget);
      // 折扣後價格與加刪除線的原價同時出現，格式為 NT$ + 千分位 + 兩位小數。
      expect(find.text('NT\$8.94'), findsOneWidget);
      expect(find.text('NT\$9.99'), findsOneWidget);
      expect(find.text('有貨'), findsOneWidget);
      // 分類列：「全部」+ 由裸陣列解析出來、且已轉成中文的分類。
      expect(find.text('全部'), findsOneWidget);
      expect(find.text('美妝'), findsOneWidget);
      expect(find.text('女性上衣'), findsOneWidget);
      // total 只有 1 筆，頁尾應立刻顯示載完。
      expect(find.text('已顯示全部 1 項商品'), findsOneWidget);
      // 沒有 brand 的商品不得顯示 null。
      expect(find.textContaining('null'), findsNothing);

      await tester.tap(find.text('測試商品'));
      await tester.pumpAndSettle();

      // 詳情頁首屏：標題區與底部操作列。
      expect(find.text('品牌：未提供'), findsOneWidget);
      expect(find.byType(ProductDetailActionBar), findsOneWidget);
      expect(find.text('加入購物車'), findsOneWidget);
    });

    testWidgets('切換版面：兩欄 Grid ↔ 單欄列表', (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(_hostApp(_stubApiClient()));
      await tester.pumpAndSettle();

      expect(find.byType(ProductGridCard), findsOneWidget);

      await tester.tap(find.byTooltip('切換為單欄列表'));
      await tester.pumpAndSettle();

      expect(find.byType(ProductListTile), findsOneWidget);
      expect(find.byType(ProductGridCard), findsNothing);

      await tester.tap(find.byTooltip('切換為兩欄檢視'));
      await tester.pumpAndSettle();

      expect(find.byType(ProductGridCard), findsOneWidget);
    });

    testWidgets('選分類會清空搜尋框，並改打分類端點', (WidgetTester tester) async {
      _useMobileSurface(tester);
      final paths = <String>[];

      await tester.pumpWidget(_hostApp(_stubApiClient(requestedPaths: paths)));
      await tester.pumpAndSettle();
      expect(paths, ['/products']);

      await tester.enterText(find.byType(TextField), 'phone');
      await _settleAfterDebounce(tester);

      expect(paths.last, _searchPath);
      expect(find.text('phone'), findsOneWidget);

      await tester.tap(find.text('美妝'));
      await _settleAfterDebounce(tester);

      expect(paths.last, '/products/category/beauty');
      // provider 清得掉條件但清不掉 TextEditingController，UI 必須自己清。
      expect(find.text('phone'), findsNothing);
      expect(_chipStyle(tester, '美妝')?.color, AppColors.primary);
    });

    testWidgets('輸入關鍵字會清掉已選分類，chip 跟著熄滅', (WidgetTester tester) async {
      _useMobileSurface(tester);
      final paths = <String>[];

      await tester.pumpWidget(_hostApp(_stubApiClient(requestedPaths: paths)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('美妝'));
      await _settleAfterDebounce(tester);

      expect(paths.last, '/products/category/beauty');
      expect(_chipStyle(tester, '美妝')?.color, AppColors.primary);

      await tester.enterText(find.byType(TextField), 'phone');
      await _settleAfterDebounce(tester);

      // 改打搜尋端點，證明分類已從條件中移除（兩者互斥）。
      expect(paths.last, _searchPath);
      // chip 的選中態以查詢條件為準，不是 widget 自己記的，所以會跟著熄滅。
      expect(_chipStyle(tester, '美妝')?.color, AppColors.textSecondary);
      expect(_chipStyle(tester, '全部')?.color, AppColors.primary);
    });

    testWidgets('連續打字只在停止輸入後發出一次搜尋請求', (WidgetTester tester) async {
      _useMobileSurface(tester);
      final paths = <String>[];

      await tester.pumpWidget(_hostApp(_stubApiClient(requestedPaths: paths)));
      await tester.pumpAndSettle();
      paths.clear();

      for (final text in ['p', 'ph', 'pho', 'phon', 'phone']) {
        await tester.enterText(find.byType(TextField), text);
        await tester.pump(const Duration(milliseconds: 100));
      }

      // 還在 debounce 期間，一個請求都不該發出。
      expect(paths, isEmpty);

      await _settleAfterDebounce(tester);

      expect(paths, [_searchPath]);
    });

    testWidgets('骨架畫面要跟著目前版面走', (WidgetTester tester) async {
      _useMobileSurface(tester);
      // 延遲回應才觀察得到 loading 狀態。
      final client =
          _stubApiClient(responseDelay: const Duration(milliseconds: 300));

      await tester.pumpWidget(_hostApp(client));
      await tester.pump();

      // 預設兩欄，骨架也是兩欄。
      expect(find.byType(ProductGridSkeleton), findsOneWidget);
      expect(find.byType(ProductListSkeleton), findsNothing);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.byType(ProductGridCard), findsOneWidget);

      await tester.tap(find.byTooltip('切換為單欄列表'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductListTile), findsOneWidget);

      // 換條件會建立新 provider，狀態是乾淨的 loading。
      await tester.tap(find.text('美妝'));
      await tester.pump();

      // 單欄模式的骨架不能長成兩欄。
      expect(find.byType(ProductListSkeleton), findsOneWidget);
      expect(find.byType(ProductGridSkeleton), findsNothing);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.byType(ProductListTile), findsOneWidget);
    });

    testWidgets('點搜尋框以外的地方會取消 focus 收起鍵盤', (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(_hostApp(_stubApiClient()));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(_searchHasFocus(tester), isTrue);

      // 點頁尾的空白處：不是搜尋框、也不是任何按鈕。
      await tester.tap(find.text('已顯示全部 1 項商品'));
      await tester.pumpAndSettle();
      expect(_searchHasFocus(tester), isFalse);
    });

    testWidgets('點商品卡與分類 chip 的行為不被收鍵盤的手勢搶走',
        (WidgetTester tester) async {
      _useMobileSurface(tester);
      final paths = <String>[];

      await tester.pumpWidget(_hostApp(_stubApiClient(requestedPaths: paths)));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(_searchHasFocus(tester), isTrue);

      // 分類 chip：外層的 GestureDetector 較淺，手勢競技場裡輸給 InkWell。
      await tester.tap(find.text('美妝'));
      await tester.pumpAndSettle();
      expect(paths.last, '/products/category/beauty');
      expect(_searchHasFocus(tester), isFalse);

      // 商品卡仍然點得進詳情頁。
      await tester.tap(find.text('測試商品'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductDetailActionBar), findsOneWidget);
    });

    testWidgets('搜尋不到商品時顯示關鍵字，且仍可下拉刷新', (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(
        _hostApp(_stubApiClient(emptySearchResults: true)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'zzzzz');
      await _settleAfterDebounce(tester);

      expect(find.text('找不到符合「zzzzz」的商品'), findsOneWidget);
      // 內容不滿一屏也必須能下拉刷新，靠的是顯式指定的 physics。
      final scrollView =
          tester.widget<CustomScrollView>(find.byType(CustomScrollView));
      expect(scrollView.physics, isA<AlwaysScrollableScrollPhysics>());
      expect(find.byType(RefreshIndicator), findsOneWidget);
    });
  });

  group('商品詳情頁', () {
    testWidgets('顯示商品資訊與評論日期', (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(
        _hostPage(
          apiClient: _stubApiClient(),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();

      // 標題出現兩次：沉浸式 AppBar 收合後才顯示的那份（此時透明度為 0，
      // 但仍在 widget tree 內）與標題區的那份。
      expect(find.text('測試商品'), findsNWidgets(2));
      // 品牌已拆到標題區。
      expect(find.text('品牌：未提供'), findsOneWidget);
      expect(find.text('庫存 99 件'), findsOneWidget);
      expect(find.text('測試用的商品描述'), findsOneWidget);

      // 規格與評論在下方，捲下去再驗。
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();

      expect(find.text('寬 15.14 × 高 13.08 × 深 22.99'), findsOneWidget);
      // 分類已拆到商品資訊區，並轉成中文。
      expect(find.text('美妝'), findsOneWidget);
      expect(find.text('王小明'), findsOneWidget);
      // 評論日期需為 yyyy/MM/dd。
      expect(find.text('2025/04/30'), findsOneWidget);
      expect(find.textContaining('null'), findsNothing);
    });

    testWidgets('往下捲動不會拋例外，底部操作列仍在', (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(
        _hostPage(
          apiClient: _stubApiClient(),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();

      // 沉浸式 SliverAppBar 的收合進度是用 SliverLayoutBuilder 算的，
      // 這裡實際捲動一次確認 pinned header 在該組合下正常運作。
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();

      // 收合後 pinned 的標題列仍在（標題區可能還留在 cacheExtent 內，
      // 所以不去數幾份，只確認標題沒有消失）。
      expect(find.text('測試商品'), findsWidgets);
      expect(find.byType(ProductDetailActionBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('查無商品時顯示找不到資料，不出現技術訊息', (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(
        _hostPage(
          apiClient: _notFoundApiClient(),
          page: const ProductDetailPage(productId: 999),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('找不到資料'), findsOneWidget);
      expect(find.text('重試'), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      // 載入失敗時仍要有一個帶返回鈕的標題列，不能把使用者困在白畫面。
      expect(find.text('商品詳情'), findsOneWidget);
      // 沒有商品資料就不掛底部操作列。
      expect(find.byType(ProductDetailActionBar), findsNothing);
    });
  });

  group('邊界狀況', () {
    // 超長標題（40 字）+ 七位數價格：兩者都是最容易撐破版面的輸入。
    const longTitle = '超級長的商品標題用來測試截斷行為這串字剛好有四十個中文字元共計四十字元喔喔喔';

    testWidgets('320 寬 + 超長標題 + 七位數價格，兩種版面都不 overflow',
        (WidgetTester tester) async {
      _useSmallSurface(tester);

      await tester.pumpWidget(
        _hostApp(
          _stubApiClient(
            product: _product(title: longTitle, price: 1234567.5),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ProductGridCard), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('切換為單欄列表'));
      await tester.pumpAndSettle();

      expect(find.byType(ProductListTile), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 寬詳情頁 + 超長標題 + 七位數價格不 overflow',
        (WidgetTester tester) async {
      _useSmallSurface(tester);

      await tester.pumpWidget(
        _hostPage(
          apiClient: _stubApiClient(
            product: _product(title: longTitle, price: 1234567.5),
          ),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('折扣不到 0.5% 時不顯示「-0%」角標', (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(
        _hostApp(_stubApiClient(product: _product(discountPercentage: 0.4))),
      );
      await tester.pumpAndSettle();

      expect(find.text('-0%'), findsNothing);
      // 一般折扣則要顯示。
      expect(find.byType(ProductGridCard), findsOneWidget);
    });

    testWidgets('已售完商品的兩顆主按鈕停用，「立即購買」改成「已售完」',
        (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(
        _hostPage(
          apiClient: _stubApiClient(
            product: _product(availabilityStatus: 'Out of Stock'),
          ),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('立即購買'), findsNothing);
      // 庫存標籤與主按鈕各一份。
      expect(find.text('已售完'), findsNWidgets(2));

      final taps = tester.widgetList<InkWell>(
        find.descendant(
          of: find.byType(ProductDetailActionBar),
          matching: find.byType(InkWell),
        ),
      );
      // 客服與收藏仍可按，加入購物車與立即購買停用。
      expect(taps.where((w) => w.onTap == null).length, 2);
    });

    testWidgets('images 為空時退回 thumbnail，不拋 RangeError',
        (WidgetTester tester) async {
      _useMobileSurface(tester);

      await tester.pumpWidget(
        _hostPage(
          apiClient: _stubApiClient(product: _product(images: const [])),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PageView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
