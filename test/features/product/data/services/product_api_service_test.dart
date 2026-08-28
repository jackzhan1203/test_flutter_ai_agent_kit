import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test_flutter_ai_agent_kit/core/exceptions/exceptions.dart';
import 'package:test_flutter_ai_agent_kit/core/network/api_client.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_query.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/services/product_api_service.dart';

import '../../../../helpers/product_fixtures.dart';

class MockApiClient extends Mock implements ApiClient {}

/// 包一份成功回應。[data] 直接當成 body，不另外包外殼 —— 與真實後端一致。
Response<dynamic> _ok(Object? data, {String path = '/'}) {
  return Response<dynamic>(
    requestOptions: RequestOptions(path: path),
    statusCode: 200,
    data: data,
  );
}

Map<String, dynamic> _pagedJson({int total = 1}) => {
      'products': [productJson()],
      'total': total,
      'skip': 0,
      'limit': 20,
    };

/// 取出成功的資料；若其實是失敗就讓測試明確失敗，而不是拿到 null 再爆在別處。
T _dataOf<T>(Result<T> result) => result.fold(
      onSuccess: (data) => data,
      onFailure: (message, code) => fail('預期成功，卻得到失敗：$message'),
    );

/// 取出失敗的訊息與代碼。
({String message, String? code}) _failureOf<T>(Result<T> result) =>
    result.fold(
      onSuccess: (data) => fail('預期失敗，卻得到成功'),
      onFailure: (message, code) => (message: message, code: code),
    );

/// `ProductApiService` 是專案硬規則第 4 條的執行點：
/// 一律回傳 `Result<T>`，**不把例外或 dio 型別拋給上層**。
///
/// 這裡驗三件事：打對端點、成功時正確解析、失敗時一律收斂成中文 `Failure`。
void main() {
  late MockApiClient apiClient;
  late ProductApiService service;

  setUp(() {
    apiClient = MockApiClient();
    service = ProductApiService(apiClient);
  });

  /// 讓 [path] 這個端點回傳 [data]。
  void stubGet(String path, Object? data) {
    when(
      () => apiClient.get(
        path,
        query: any(named: 'query'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => _ok(data, path: path));
  }

  /// 讓 [path] 這個端點拋出 [error]（[ApiClient] 對外只拋 [AppException]）。
  void stubGetFailure(String path, AppException error) {
    when(
      () => apiClient.get(
        path,
        query: any(named: 'query'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenThrow(error);
  }

  /// 取出實際送出的 query 參數。
  Map<String, dynamic>? capturedQuery(String path) {
    return verify(
      () => apiClient.get(
        path,
        query: captureAny(named: 'query'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).captured.single as Map<String, dynamic>?;
  }

  group('getProducts 的端點選擇', () {
    test('沒有條件時打商品列表端點，不帶 q', () async {
      stubGet('/products', _pagedJson());

      await service.getProducts(
        query: const ProductQuery(),
        limit: 20,
        skip: 0,
      );

      expect(capturedQuery('/products'), {'limit': 20, 'skip': 0});
    });

    test('有關鍵字時改打搜尋端點，並帶上 q', () async {
      stubGet('/products/search', _pagedJson());

      await service.getProducts(
        query: const ProductQuery(keyword: 'phone'),
        limit: 20,
        skip: 0,
      );

      expect(
        capturedQuery('/products/search'),
        {'limit': 20, 'skip': 0, 'q': 'phone'},
      );
    });

    test('有分類時把 slug 併進路徑', () async {
      stubGet('/products/category/beauty', _pagedJson());

      await service.getProducts(
        query: const ProductQuery(categorySlug: 'beauty'),
        limit: 20,
        skip: 0,
      );

      // 分類是路徑的一部分，不是 query 參數。
      expect(capturedQuery('/products/category/beauty'), {
        'limit': 20,
        'skip': 0,
      });
    });

    test('兩者同時有值時關鍵字優先（防禦性兜底）', () async {
      // 互斥規則由 ProductQueryNotifier 保證，正常不會走到這裡；
      // 真的組出非法條件時要有確定的行為，而不是打一個不存在的端點。
      stubGet('/products/search', _pagedJson());

      await service.getProducts(
        query: const ProductQuery(keyword: 'phone', categorySlug: 'beauty'),
        limit: 20,
        skip: 0,
      );

      verify(
        () => apiClient.get(
          '/products/search',
          query: any(named: 'query'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('分頁參數原樣送出', () async {
      stubGet('/products', _pagedJson());

      await service.getProducts(
        query: const ProductQuery(),
        limit: 20,
        skip: 40,
      );

      expect(capturedQuery('/products'), {'limit': 20, 'skip': 40});
    });

    test('cancelToken 傳得到 ApiClient', () async {
      // provider 靠它在頁面離開時中止請求；斷在這一層就永遠取消不掉。
      stubGet('/products', _pagedJson());
      final token = CancelToken();

      await service.getProducts(
        query: const ProductQuery(),
        limit: 20,
        skip: 0,
        cancelToken: token,
      );

      final captured = verify(
        () => apiClient.get(
          '/products',
          query: any(named: 'query'),
          cancelToken: captureAny(named: 'cancelToken'),
        ),
      ).captured.single;
      expect(captured, same(token));
    });
  });

  group('getProducts 的結果', () {
    test('成功時包成 Success 並解析出商品', () async {
      stubGet('/products', _pagedJson(total: 194));

      final result = await service.getProducts(
        query: const ProductQuery(),
        limit: 20,
        skip: 0,
      );

      final paged = _dataOf(result);
      expect(paged.products, hasLength(1));
      expect(paged.products.single.title, '測試商品');
      expect(paged.total, 194);
    });

    test('AppException 轉成 Failure，訊息與代碼原樣帶出', () async {
      stubGetFailure(
        '/products',
        const AppException(
          message: '伺服器發生錯誤，請稍後再試',
          code: '500',
          type: AppErrorType.server,
        ),
      );

      final result = await service.getProducts(
        query: const ProductQuery(),
        limit: 20,
        skip: 0,
      );

      final failure = _failureOf(result);
      expect(failure.message, '伺服器發生錯誤，請稍後再試');
      expect(failure.code, '500');
    });

    test('例外不會外洩到上層', () async {
      // 硬規則第 4 條：資料層不把例外拋給上層。
      stubGetFailure('/products', const AppException(message: '連線失敗，請稍後再試'));

      await expectLater(
        service.getProducts(
          query: const ProductQuery(),
          limit: 20,
          skip: 0,
        ),
        completes,
      );
    });

    test('解析失敗時依當下的條件給對應的中文兜底訊息', () async {
      // 回傳結構不符預期（例如後端改欄位），必須收斂成使用者看得懂的訊息，
      // 而且要說出「剛才在做什麼」，不是萬用的一句「失敗」。
      const cases = [
        (ProductQuery(), '/products', '取得商品列表失敗'),
        (ProductQuery(keyword: 'phone'), '/products/search', '搜尋商品失敗'),
        (
          ProductQuery(categorySlug: 'beauty'),
          '/products/category/beauty',
          '取得分類商品失敗',
        ),
      ];

      for (final (query, path, expected) in cases) {
        final client = MockApiClient();
        when(
          () => client.get(
            path,
            query: any(named: 'query'),
            cancelToken: any(named: 'cancelToken'),
          ),
        ).thenAnswer((_) async => _ok('這不是預期的結構', path: path));

        final result = await ProductApiService(client).getProducts(
          query: query,
          limit: 20,
          skip: 0,
        );

        expect(_failureOf(result).message, expected, reason: '條件：$query');
        expect(_failureOf(result).code, isNull);
      }
    });
  });

  group('getCategories', () {
    test('裸陣列在這一層展開成 ProductCategory 清單', () async {
      // 這個端點沒有外層 key，展開的責任在資料層而不是 model。
      stubGet('/products/categories', categoriesJson);

      final categories = _dataOf(await service.getCategories());

      expect(categories, hasLength(2));
      expect(categories.first.slug, 'beauty');
      expect(categories.first.name, 'Beauty');
      expect(categories.last.slug, 'tops');
    });

    test('回應為 null 時是空清單的 Success，不是 Failure', () async {
      stubGet('/products/categories', null);

      expect(_dataOf(await service.getCategories()), isEmpty);
    });

    test('空陣列是空清單的 Success', () async {
      stubGet('/products/categories', const <Map<String, dynamic>>[]);

      expect(_dataOf(await service.getCategories()), isEmpty);
    });

    test('AppException 轉成 Failure', () async {
      stubGetFailure(
        '/products/categories',
        const AppException(
          message: '網路連線異常，請檢查網路狀態',
          type: AppErrorType.network,
        ),
      );

      expect(
        _failureOf(await service.getCategories()).message,
        '網路連線異常，請檢查網路狀態',
      );
    });

    test('解析失敗時給中文兜底訊息', () async {
      stubGet('/products/categories', const [
        {'slug': 'beauty'},
      ]);

      expect(
        _failureOf(await service.getCategories()).message,
        '取得商品分類失敗',
      );
    });

    test('cancelToken 傳得到 ApiClient', () async {
      stubGet('/products/categories', categoriesJson);
      final token = CancelToken();

      await service.getCategories(cancelToken: token);

      final captured = verify(
        () => apiClient.get(
          '/products/categories',
          query: any(named: 'query'),
          cancelToken: captureAny(named: 'cancelToken'),
        ),
      ).captured.single;
      expect(captured, same(token));
    });
  });

  group('getProduct', () {
    test('把 id 併進路徑並解析出商品', () async {
      stubGet('/products/7', productJson(id: 7, title: '第七號商品'));

      final product = _dataOf(await service.getProduct(7));

      expect(product.id, 7);
      expect(product.title, '第七號商品');
      // 詳情頁要用到評論，必須一起解析出來。
      expect(product.reviews, hasLength(1));
    });

    test('404 轉成 Failure，訊息已是中文', () async {
      stubGetFailure(
        '/products/999',
        const AppException(
          message: '找不到資料',
          code: '404',
          type: AppErrorType.notFound,
        ),
      );

      final failure = _failureOf(await service.getProduct(999));

      expect(failure.message, '找不到資料');
      expect(failure.code, '404');
    });

    test('解析失敗時給中文兜底訊息', () async {
      stubGet('/products/1', '這不是預期的結構');

      expect(_failureOf(await service.getProduct(1)).message, '取得商品資料失敗');
    });

    test('cancelToken 傳得到 ApiClient', () async {
      stubGet('/products/1', productJson());
      final token = CancelToken();

      await service.getProduct(1, cancelToken: token);

      final captured = verify(
        () => apiClient.get(
          '/products/1',
          query: any(named: 'query'),
          cancelToken: captureAny(named: 'cancelToken'),
        ),
      ).captured.single;
      expect(captured, same(token));
    });
  });
}
