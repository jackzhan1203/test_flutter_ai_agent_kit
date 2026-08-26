import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/core/network/api_client.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_theme.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/pages/product_detail_page.dart';
import 'package:test_flutter_ai_agent_kit/main.dart';

/// 一筆沒有 brand 的商品，用來確認缺欄位時不會崩潰也不會顯示 null。
const Map<String, dynamic> _productJson = {
  'id': 1,
  'title': '測試商品',
  'description': '測試用的商品描述',
  'category': 'beauty',
  'price': 9.99,
  'discountPercentage': 10.48,
  'rating': 2.56,
  'stock': 99,
  'tags': ['beauty'],
  'weight': 4,
  'dimensions': {'width': 15.14, 'height': 13.08, 'depth': 22.99},
  'warrantyInformation': '1 week warranty',
  'shippingInformation': 'Ships in 3-5 business days',
  'availabilityStatus': 'In Stock',
  'returnPolicy': 'No return policy',
  'reviews': [
    {
      'rating': 3,
      'comment': '不推薦',
      'date': '2025-04-30T09:41:02.053Z',
      'reviewerName': '王小明',
      'reviewerEmail': 'test@example.com',
    },
  ],
  'meta': {
    'createdAt': '2025-04-30T09:41:02.053Z',
    'updatedAt': '2025-04-30T09:41:02.053Z',
    'barcode': '5784719087687',
  },
  'images': ['https://example.com/1.webp'],
  'thumbnail': 'https://example.com/thumbnail.webp',
};

/// 以攔截器依路徑回應固定資料，測試不對外連線。
///
/// `/products` 回分頁包裝，`/products/{id}` 回商品物件本身 —— 與真實後端一致。
ApiClient _stubApiClient() {
  final client = ApiClient(baseUrl: 'https://stub.local');

  client.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response<Map<String, dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: options.path == '/products'
              ? const {
                  'products': [_productJson],
                  'total': 1,
                  'skip': 0,
                  'limit': 20,
                }
              : _productJson,
        ),
      ),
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

/// 包一層 MaterialApp，讓被測頁面能單獨掛載。
Widget _hostPage({required ApiClient apiClient, required Widget page}) {
  return ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(apiClient)],
    child: MaterialApp(theme: AppTheme.lightTheme, home: page),
  );
}

void main() {
  testWidgets('App 啟動後在商品列表顯示商品內容', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(_stubApiClient())],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('商品'), findsOneWidget);
    expect(find.text('測試商品'), findsOneWidget);
    // 折扣後價格與加刪除線的原價同時出現。
    expect(find.text('\$8.94'), findsOneWidget);
    expect(find.text('\$9.99'), findsOneWidget);
    expect(find.text('有貨'), findsOneWidget);
    // 沒有 brand 的商品不得顯示 null。
    expect(find.textContaining('null'), findsNothing);

    // 點擊項目應經路由進入詳情頁。
    await tester.tap(find.text('測試商品'));
    await tester.pumpAndSettle();

    expect(find.text('商品詳情'), findsOneWidget);
    expect(find.text('測試用的商品描述'), findsOneWidget);
  });

  testWidgets('詳情頁顯示商品資訊與評論日期', (WidgetTester tester) async {
    await tester.pumpWidget(
      _hostPage(
        apiClient: _stubApiClient(),
        page: const ProductDetailPage(productId: 1),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('測試商品'), findsOneWidget);
    expect(find.text('品牌：未提供　分類：beauty'), findsOneWidget);
    expect(find.text('庫存 99 件'), findsOneWidget);
    expect(find.text('寬 15.14 × 高 13.08 × 深 22.99'), findsOneWidget);
    expect(find.text('王小明'), findsOneWidget);
    // 評論日期需為 yyyy/MM/dd。
    expect(find.text('2025/04/30'), findsOneWidget);
    expect(find.textContaining('null'), findsNothing);
  });

  testWidgets('查無商品時顯示找不到資料，不出現技術訊息', (WidgetTester tester) async {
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
  });
}
