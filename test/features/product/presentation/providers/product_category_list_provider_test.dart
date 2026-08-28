import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_category.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/services/product_api_service.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_category_list_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_error_view.dart';

import '../../../../helpers/provider_container.dart';

class MockProductApiService extends Mock implements ProductApiService {}

const _categories = [
  ProductCategory(
    slug: 'beauty',
    name: 'Beauty',
    url: 'https://stub.local/products/category/beauty',
  ),
  ProductCategory(
    slug: 'tops',
    name: 'Tops',
    url: 'https://stub.local/products/category/tops',
  ),
];

void main() {
  late MockProductApiService service;

  setUp(() => service = MockProductApiService());

  ProviderContainer containerWith() => createContainer(
        overrides: [productApiServiceProvider.overrideWithValue(service)],
      );

  void stubCategories(Result<List<ProductCategory>> result) {
    when(() => service.getCategories(cancelToken: any(named: 'cancelToken')))
        .thenAnswer((_) async => result);
  }

  group('成功路徑', () {
    test('取得分類清單並保持後端順序', () async {
      stubCategories(const Success(_categories));
      final container = containerWith();
      keepAlive(container, productCategoryListProvider);

      final categories =
          await container.read(productCategoryListProvider.future);

      expect(categories.map((e) => e.slug), ['beauty', 'tops']);
    });

    test('後端真的沒有分類時是空清單，且不是錯誤狀態', () async {
      stubCategories(const Success(<ProductCategory>[]));
      final container = containerWith();
      keepAlive(container, productCategoryListProvider);

      expect(await container.read(productCategoryListProvider.future), isEmpty);
      expect(container.read(productCategoryListProvider).hasError, isFalse);
    });

    test('cancelToken 有建立並傳給資料層', () async {
      stubCategories(const Success(_categories));
      final container = containerWith();
      keepAlive(container, productCategoryListProvider);

      await container.read(productCategoryListProvider.future);

      final captured = verify(
        () => service.getCategories(cancelToken: captureAny(named: 'cancelToken')),
      ).captured.single;
      expect(captured, isA<CancelToken>());
    });
  });

  group('失敗路徑', () {
    test('載入失敗時進入 error 狀態，**不會**被吞成空清單', () async {
      // 吞成空清單的話，畫面會顯示成「這個 App 沒有分類」，
      // 使用者連重試的入口都看不到 —— 這是這個 provider 最重要的一條約束。
      stubCategories(const Failure(message: '網路連線異常，請檢查網路狀態'));
      final container = containerWith();
      keepAlive(container, productCategoryListProvider);

      await expectLater(
        container.read(productCategoryListProvider.future),
        throwsA(anything),
      );

      final state = container.read(productCategoryListProvider);
      expect(state.hasError, isTrue);
      // 沒有資料就是沒有資料 —— 不能給一個空清單讓 UI 以為載入成功了。
      expect(state.value, isNull);
    });

    test('錯誤訊息還原成資料層給的中文', () async {
      stubCategories(const Failure(message: '伺服器發生錯誤，請稍後再試', code: '500'));
      final container = containerWith();
      keepAlive(container, productCategoryListProvider);

      await expectLater(
        container.read(productCategoryListProvider.future),
        throwsA(anything),
      );

      expect(
        productErrorMessage(container.read(productCategoryListProvider).error!),
        '伺服器發生錯誤，請稍後再試',
      );
    });
  });

  group('重試', () {
    test('invalidate 後重新取得，狀態可從 error 回到 data', () async {
      stubCategories(const Failure(message: '網路連線異常，請檢查網路狀態'));
      final container = containerWith();
      keepAlive(container, productCategoryListProvider);

      await expectLater(
        container.read(productCategoryListProvider.future),
        throwsA(anything),
      );

      stubCategories(const Success(_categories));
      container.invalidate(productCategoryListProvider);

      expect(
        await container.read(productCategoryListProvider.future),
        hasLength(2),
      );
      expect(container.read(productCategoryListProvider).hasError, isFalse);
    });
  });
}
