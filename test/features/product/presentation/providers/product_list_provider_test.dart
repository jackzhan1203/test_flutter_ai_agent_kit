import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/paged_products.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_query.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/services/product_api_service.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_list_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_error_view.dart';

import '../../../../helpers/product_fixtures.dart';
import '../../../../helpers/provider_container.dart';

class MockProductApiService extends Mock implements ProductApiService {}

/// 與 `ProductListNotifier` 內的 `_pageSize` 一致。
const int _pageSize = 20;

const ProductQuery _allProducts = ProductQuery();

/// 讓排在後面的 microtask 有機會執行，用來觀察「請求已送出但還沒回來」的中間狀態。
Future<void> _flush() => Future<void>.delayed(Duration.zero);

/// `ProductListNotifier` 是全專案最複雜的一段邏輯：分頁追加、
/// 進行中與失敗的旗標、以及「舊請求回來時不可寫回新狀態」的過期判斷。
///
/// 這些錯誤都不會讓程式崩潰，只會讓商品重複、消失或 skip 算錯 ——
/// `flutter analyze` 抓不到，手動測也很難重現，只能靠測試守住。
void main() {
  late MockProductApiService service;

  setUp(() => service = MockProductApiService());

  ProviderContainer containerWith() => createContainer(
        overrides: [productApiServiceProvider.overrideWithValue(service)],
      );

  /// 讓「條件 [query] + 位移 [skip]」這一批請求回傳 [result]。
  void stubPage({
    ProductQuery query = _allProducts,
    required int skip,
    required Result<PagedProducts> result,
  }) {
    when(
      () => service.getProducts(
        query: query,
        limit: _pageSize,
        skip: skip,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => result);
  }

  /// 同上，但由呼叫端用 [future] 決定何時回應，用來觀察進行中的狀態。
  void stubPendingPage({
    ProductQuery query = _allProducts,
    required int skip,
    required Future<Result<PagedProducts>> future,
  }) {
    when(
      () => service.getProducts(
        query: query,
        limit: _pageSize,
        skip: skip,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) => future);
  }

  /// 目前的列表狀態（必定已有資料）。
  ProductListState stateOf(
    ProviderContainer container, [
    ProductQuery query = _allProducts,
  ]) =>
      container.read(productListProvider(query)).value!;

  ProductListNotifier notifierOf(
    ProviderContainer container, [
    ProductQuery query = _allProducts,
  ]) =>
      container.read(productListProvider(query).notifier);

  /// 確認某一批請求從未被送出。
  void verifyNeverRequested({
    ProductQuery query = _allProducts,
    required int skip,
  }) {
    verifyNever(
      () => service.getProducts(
        query: query,
        limit: _pageSize,
        skip: skip,
        cancelToken: any(named: 'cancelToken'),
      ),
    );
  }

  /// 建好容器、掛上監聽並完成首次載入。
  Future<ProviderContainer> loadedContainer({
    ProductQuery query = _allProducts,
    int itemCount = _pageSize,
    int total = 40,
  }) async {
    stubPage(
      query: query,
      skip: 0,
      result: Success(
        buildPaged(products: buildProducts(itemCount), total: total),
      ),
    );

    final container = containerWith();
    keepAlive(container, productListProvider(query));
    await container.read(productListProvider(query).future);

    return container;
  }

  group('首次載入', () {
    test('成功時帶出商品與總筆數', () async {
      final container = await loadedContainer(itemCount: 20, total: 194);

      expect(stateOf(container).products, hasLength(20));
      expect(stateOf(container).total, 194);
      expect(stateOf(container).isLoadingMore, isFalse);
      expect(stateOf(container).loadMoreErrorMessage, isNull);
    });

    test('首批固定從第 0 筆開始、取一頁的量', () async {
      final container = await loadedContainer();

      verify(
        () => service.getProducts(
          query: _allProducts,
          limit: _pageSize,
          skip: 0,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
      expect(container.read(productListProvider(_allProducts)).hasValue, isTrue);
    });

    test('還有未載入的商品時 hasMore 為真', () async {
      final container = await loadedContainer(itemCount: 20, total: 40);

      expect(stateOf(container).hasMore, isTrue);
    });

    test('已載入筆數等於總筆數時 hasMore 為偽', () async {
      final container = await loadedContainer(itemCount: 20, total: 20);

      expect(stateOf(container).hasMore, isFalse);
    });

    test('查詢條件原樣傳給資料層', () async {
      const query = ProductQuery(keyword: 'phone');
      final container = await loadedContainer(query: query);

      verify(
        () => service.getProducts(
          query: query,
          limit: _pageSize,
          skip: 0,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
      expect(container.read(productListProvider(query)).hasValue, isTrue);
    });

    test('不同查詢條件是不同的 provider，各自請求各自的資料', () async {
      // 條件是 family 參數而不是 watch 進來的依賴，換條件就換一個 Notifier 實例；
      // 若共用實例，舊條件的請求會把結果寫進新條件的狀態。
      const keyword = ProductQuery(keyword: 'phone');
      const category = ProductQuery(categorySlug: 'beauty');

      stubPage(
        query: keyword,
        skip: 0,
        result: Success(
          buildPaged(products: buildProducts(1, startId: 100), total: 1),
        ),
      );
      stubPage(
        query: category,
        skip: 0,
        result: Success(
          buildPaged(products: buildProducts(2, startId: 200), total: 2),
        ),
      );

      final container = containerWith();
      keepAlive(container, productListProvider(keyword));
      keepAlive(container, productListProvider(category));

      await container.read(productListProvider(keyword).future);
      await container.read(productListProvider(category).future);

      expect(stateOf(container, keyword).products.single.id, 100);
      expect(stateOf(container, category).products.map((e) => e.id), [200, 201]);
    });

    test('失敗時進入 error 狀態，訊息為資料層給的中文', () async {
      stubPage(
        skip: 0,
        result: const Failure(message: '取得商品列表失敗'),
      );
      final container = containerWith();
      keepAlive(container, productListProvider(_allProducts));

      await expectLater(
        container.read(productListProvider(_allProducts).future),
        throwsA(anything),
      );

      final state = container.read(productListProvider(_allProducts));
      expect(state.hasError, isTrue);
      expect(productErrorMessage(state.error!), '取得商品列表失敗');
    });

    test('cancelToken 有建立並傳給資料層', () async {
      await loadedContainer();

      final captured = verify(
        () => service.getProducts(
          query: _allProducts,
          limit: _pageSize,
          skip: 0,
          cancelToken: captureAny(named: 'cancelToken'),
        ),
      ).captured.single;
      expect(captured, isA<CancelToken>());
    });
  });

  group('loadMore 的守門條件', () {
    test('已經載完時不發請求', () async {
      final container = await loadedContainer(itemCount: 20, total: 20);

      await notifierOf(container).loadMore();

      verifyNeverRequested(skip: 20);
      expect(stateOf(container).isLoadingMore, isFalse);
    });

    test('前一批還在載入時不重複發請求', () async {
      // 使用者快速連續滑到底會觸發多次；沒擋住就會拿到兩批一樣的商品。
      final pending = Completer<Result<PagedProducts>>();
      final container = await loadedContainer(itemCount: 20, total: 60);
      stubPendingPage(skip: 20, future: pending.future);

      final first = notifierOf(container).loadMore();
      await _flush();
      final second = notifierOf(container).loadMore();

      pending.complete(
        Success(
          buildPaged(products: buildProducts(20, startId: 21), total: 60),
        ),
      );
      await Future.wait([first, second]);

      verify(
        () => service.getProducts(
          query: _allProducts,
          limit: _pageSize,
          skip: 20,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
      expect(stateOf(container).products, hasLength(40));
    });

    test('下拉刷新期間不發請求，避免用舊筆數算出錯誤的 skip', () async {
      // 刷新時 state.value 仍是舊資料（Riverpod 會保留前一份），
      // 只看 value 不看 isLoading 的話，會用舊的 20 筆去要 skip=20，
      // 但刷新後的第一頁其實才剛要回來 —— 兩者一拼接就重複或跳號。
      final container = await loadedContainer(itemCount: 20, total: 60);

      final refresh = Completer<Result<PagedProducts>>();
      stubPendingPage(skip: 0, future: refresh.future);
      container.invalidate(productListProvider(_allProducts));

      final refreshing = container.read(productListProvider(_allProducts));
      expect(refreshing.isLoading, isTrue, reason: '刷新中');
      expect(refreshing.value, isNotNull, reason: '刷新中仍保留舊資料');

      await notifierOf(container).loadMore();

      verifyNeverRequested(skip: 20);

      refresh.complete(
        Success(buildPaged(products: buildProducts(20), total: 60)),
      );
      await container.read(productListProvider(_allProducts).future);
      expect(stateOf(container).products, hasLength(20));
    });

    test('首次載入失敗時不發請求', () async {
      stubPage(skip: 0, result: const Failure(message: '取得商品列表失敗'));
      final container = containerWith();
      keepAlive(container, productListProvider(_allProducts));

      await expectLater(
        container.read(productListProvider(_allProducts).future),
        throwsA(anything),
      );

      await notifierOf(container).loadMore();

      verifyNeverRequested(skip: 20);
    });
  });

  group('loadMore 成功', () {
    test('以目前已載入的筆數當 skip', () async {
      final container = await loadedContainer(itemCount: 20, total: 60);
      stubPage(
        skip: 20,
        result: Success(
          buildPaged(products: buildProducts(20, startId: 21), total: 60),
        ),
      );

      await notifierOf(container).loadMore();

      verify(
        () => service.getProducts(
          query: _allProducts,
          limit: _pageSize,
          skip: 20,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('新商品接在尾端，順序不變也不重複', () async {
      final container = await loadedContainer(itemCount: 20, total: 40);
      stubPage(
        skip: 20,
        result: Success(
          buildPaged(products: buildProducts(20, startId: 21), total: 40),
        ),
      );

      await notifierOf(container).loadMore();

      final ids = stateOf(container).products.map((e) => e.id).toList();
      expect(ids, hasLength(40));
      expect(ids.first, 1);
      expect(ids.last, 40);
      expect(ids.toSet(), hasLength(40), reason: '不得有重複商品');
    });

    test('載入中 isLoadingMore 為真，完成後回到偽', () async {
      final pending = Completer<Result<PagedProducts>>();
      final container = await loadedContainer(itemCount: 20, total: 40);
      stubPendingPage(skip: 20, future: pending.future);

      final loading = notifierOf(container).loadMore();
      await _flush();

      expect(stateOf(container).isLoadingMore, isTrue);
      expect(stateOf(container).products, hasLength(20), reason: '追加前不動既有清單');

      pending.complete(
        Success(
          buildPaged(products: buildProducts(20, startId: 21), total: 40),
        ),
      );
      await loading;

      expect(stateOf(container).isLoadingMore, isFalse);
      expect(stateOf(container).products, hasLength(40));
    });

    test('總筆數以新回應為準', () async {
      // 期間有商品被下架，total 會變小；沿用舊值會讓 hasMore 永遠為真、無限往下要。
      final container = await loadedContainer(itemCount: 20, total: 60);
      stubPage(
        skip: 20,
        result: Success(
          buildPaged(products: buildProducts(10, startId: 21), total: 30),
        ),
      );

      await notifierOf(container).loadMore();

      expect(stateOf(container).total, 30);
      expect(stateOf(container).products, hasLength(30));
      expect(stateOf(container).hasMore, isFalse);
    });

    test('連續載入兩批，skip 依序遞增', () async {
      final container = await loadedContainer(itemCount: 20, total: 60);
      stubPage(
        skip: 20,
        result: Success(
          buildPaged(products: buildProducts(20, startId: 21), total: 60),
        ),
      );
      stubPage(
        skip: 40,
        result: Success(
          buildPaged(products: buildProducts(20, startId: 41), total: 60),
        ),
      );

      await notifierOf(container).loadMore();
      await notifierOf(container).loadMore();

      expect(stateOf(container).products, hasLength(60));
      expect(stateOf(container).products.last.id, 60);
      expect(stateOf(container).hasMore, isFalse);
    });
  });

  group('loadMore 失敗', () {
    test('已載入的商品不會被清掉', () async {
      // 追加失敗就把整頁清空，是這種分頁最惱人的退化。
      final container = await loadedContainer(itemCount: 20, total: 40);
      stubPage(skip: 20, result: const Failure(message: '取得商品列表失敗'));

      await notifierOf(container).loadMore();

      expect(stateOf(container).products, hasLength(20));
    });

    test('記下失敗訊息，但整體仍是 data 而不是 error', () async {
      final container = await loadedContainer(itemCount: 20, total: 40);
      stubPage(skip: 20, result: const Failure(message: '取得商品列表失敗'));

      await notifierOf(container).loadMore();

      final async = container.read(productListProvider(_allProducts));
      expect(async.hasError, isFalse, reason: '整頁不該變成錯誤畫面');
      expect(async.hasValue, isTrue);
      expect(stateOf(container).loadMoreErrorMessage, '取得商品列表失敗');
      expect(stateOf(container).isLoadingMore, isFalse);
    });

    test('失敗後仍可再試，成功時會清掉上一次的錯誤訊息', () async {
      final container = await loadedContainer(itemCount: 20, total: 40);
      stubPage(skip: 20, result: const Failure(message: '取得商品列表失敗'));

      await notifierOf(container).loadMore();
      expect(stateOf(container).loadMoreErrorMessage, isNotNull);

      stubPage(
        skip: 20,
        result: Success(
          buildPaged(products: buildProducts(20, startId: 21), total: 40),
        ),
      );
      await notifierOf(container).loadMore();

      expect(stateOf(container).loadMoreErrorMessage, isNull);
      expect(stateOf(container).products, hasLength(40));
    });

    test('重試期間就先清掉錯誤訊息，不會與載入中的狀態並存', () async {
      final pending = Completer<Result<PagedProducts>>();
      final container = await loadedContainer(itemCount: 20, total: 40);
      stubPage(skip: 20, result: const Failure(message: '取得商品列表失敗'));

      await notifierOf(container).loadMore();
      expect(stateOf(container).loadMoreErrorMessage, isNotNull);

      stubPendingPage(skip: 20, future: pending.future);
      final retry = notifierOf(container).loadMore();
      await _flush();

      expect(stateOf(container).isLoadingMore, isTrue);
      expect(stateOf(container).loadMoreErrorMessage, isNull);

      pending.complete(
        Success(
          buildPaged(products: buildProducts(20, startId: 21), total: 40),
        ),
      );
      await retry;
    });
  });

  group('過期的請求', () {
    test('刷新期間回來的舊分頁結果不會寫回新狀態', () async {
      // loadMore 送出後、回來之前若發生刷新，這一份結果就是過期的：
      // 新的第一頁已經重排過，把舊的第二頁接上去只會產生錯亂的清單。
      final stalePage = Completer<Result<PagedProducts>>();
      final container = await loadedContainer(itemCount: 20, total: 60);
      stubPendingPage(skip: 20, future: stalePage.future);

      final stale = notifierOf(container).loadMore();
      await _flush();
      expect(stateOf(container).isLoadingMore, isTrue);

      // 刷新：build() 重跑並換上新的 cancelToken。
      stubPage(
        skip: 0,
        result: Success(buildPaged(products: buildProducts(20), total: 60)),
      );
      container.invalidate(productListProvider(_allProducts));
      await container.read(productListProvider(_allProducts).future);

      // 過期的第二頁這時才回來。
      stalePage.complete(
        Success(
          buildPaged(products: buildProducts(20, startId: 21), total: 60),
        ),
      );
      await stale;

      expect(
        stateOf(container).products,
        hasLength(20),
        reason: '過期結果不得追加進刷新後的清單',
      );
      expect(stateOf(container).isLoadingMore, isFalse);
      expect(stateOf(container).loadMoreErrorMessage, isNull);
    });

    test('過期的失敗結果同樣不會寫回錯誤訊息', () async {
      final stalePage = Completer<Result<PagedProducts>>();
      final container = await loadedContainer(itemCount: 20, total: 60);
      stubPendingPage(skip: 20, future: stalePage.future);

      final stale = notifierOf(container).loadMore();
      await _flush();

      stubPage(
        skip: 0,
        result: Success(buildPaged(products: buildProducts(20), total: 60)),
      );
      container.invalidate(productListProvider(_allProducts));
      await container.read(productListProvider(_allProducts).future);

      stalePage.complete(const Failure(message: '取得商品列表失敗'));
      await stale;

      // 刷新後的畫面不該冒出一則來自上一輪操作的錯誤。
      expect(stateOf(container).loadMoreErrorMessage, isNull);
    });
  });
}
