import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/core/network/api_client.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_theme.dart';
import 'package:test_flutter_ai_agent_kit/main.dart';

import 'product_fixtures.dart';

const String categoriesPath = '/products/categories';
const String searchPath = '/products/search';

/// 是否為「取一批商品」的端點。列表、搜尋、分類三者回傳結構完全相同。
bool isProductListPath(String path) {
  return path == '/products' ||
      path == searchPath ||
      path.startsWith('/products/category/');
}

/// 以攔截器依路徑回應固定資料，測試不對外連線。
///
/// 頁面測試刻意注入**真的** [ApiClient] 而不是 mock 掉資料層 ——
/// 這樣才連 JSON 解析與 `DioException` 的錯誤映射一起驗到，
/// 涵蓋 page → provider → service → ApiClient 的完整路徑。
///
/// - [product]：要回傳的商品，預設為 [productJson] 的預設值。
/// - [emptySearchResults]：搜尋端點回空清單，用來驗「找不到商品」的文案。
/// - [requestedPaths]：傳入時會把商品請求的路徑依序記下來，
///   用來驗證「條件變了到底打哪個端點」。
/// - [responseDelay]：延遲回應，讓 loading 狀態在測試中觀察得到。
ApiClient stubApiClient({
  Map<String, dynamic>? product,
  bool emptySearchResults = false,
  List<String>? requestedPaths,
  Duration responseDelay = Duration.zero,
}) {
  final json = product ?? productJson();
  final client = ApiClient(baseUrl: 'https://stub.local');

  Object dataFor(String path) {
    if (path == categoriesPath) return categoriesJson;

    if (isProductListPath(path)) {
      final isEmpty = emptySearchResults && path == searchPath;
      return {
        'products': isEmpty ? const [] : [json],
        'total': isEmpty ? 0 : 1,
        'skip': 0,
        'limit': 20,
      };
    }

    return json;
  }

  client.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        if (requestedPaths != null && isProductListPath(options.path)) {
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
ApiClient notFoundApiClient() {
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
Widget hostApp(ApiClient apiClient) {
  return ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(apiClient)],
    child: const App(),
  );
}

/// 包一層 MaterialApp，讓被測頁面能單獨掛載。
///
/// 一併掛上 `lockTextScale`，與 `main.dart` 的實際環境一致。
Widget hostPage({required ApiClient apiClient, required Widget page}) {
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
void useSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 一般手機尺寸。
void useMobileSurface(WidgetTester tester) =>
    useSurface(tester, const Size(390, 844));

/// iPhone SE。Grid 卡寬只有 148，是版面最吃緊的情況。
void useSmallSurface(WidgetTester tester) =>
    useSurface(tester, const Size(320, 568));

/// 等 debounce（400ms）觸發並讓後續的請求與重建都跑完。
Future<void> settleAfterDebounce(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

/// 掛一個不依賴任何 provider 的元件。
///
/// 純元件（只接值與 callback）不必為了測試而準備 `ApiClient` 與 `ProviderScope`
/// —— 介面越窄的元件，測試外框就越薄。
Widget hostWidget(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    builder: AppTheme.lockTextScale,
    home: Scaffold(body: child),
  );
}
