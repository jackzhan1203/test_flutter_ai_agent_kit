import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/services/product_api_service.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_detail_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_error_view.dart';

import '../../../../helpers/product_fixtures.dart';
import '../../../../helpers/provider_container.dart';

class MockProductApiService extends Mock implements ProductApiService {}

void main() {
  late MockProductApiService service;

  setUp(() => service = MockProductApiService());

  ProviderContainer containerWith() => createContainer(
        overrides: [productApiServiceProvider.overrideWithValue(service)],
      );

  void stubProduct(int id, Result<Product> result) {
    when(() => service.getProduct(id, cancelToken: any(named: 'cancelToken')))
        .thenAnswer((_) async => result);
  }

  group('成功路徑', () {
    test('取得指定 id 的商品', () async {
      stubProduct(7, Success(buildProduct(id: 7, title: '第七號商品')));
      final container = containerWith();
      keepAlive(container, productDetailProvider(7));

      final product = await container.read(productDetailProvider(7).future);

      expect(product.id, 7);
      expect(product.title, '第七號商品');
      verify(() => service.getProduct(7, cancelToken: any(named: 'cancelToken')))
          .called(1);
    });

    test('不同 id 各自取得，互不共用快取', () async {
      // family 的 key 是商品 id；共用了就會在切換商品時顯示上一筆的資料。
      stubProduct(1, Success(buildProduct(id: 1, title: '商品一')));
      stubProduct(2, Success(buildProduct(id: 2, title: '商品二')));
      final container = containerWith();
      keepAlive(container, productDetailProvider(1));
      keepAlive(container, productDetailProvider(2));

      expect(
        (await container.read(productDetailProvider(1).future)).title,
        '商品一',
      );
      expect(
        (await container.read(productDetailProvider(2).future)).title,
        '商品二',
      );
    });

    test('cancelToken 有建立並傳給資料層', () async {
      // 離開頁面時要靠它中止請求，沒傳等於取消不掉。
      stubProduct(1, Success(buildProduct()));
      final container = containerWith();
      keepAlive(container, productDetailProvider(1));

      await container.read(productDetailProvider(1).future);

      final captured = verify(
        () => service.getProduct(1, cancelToken: captureAny(named: 'cancelToken')),
      ).captured.single;
      expect(captured, isA<CancelToken>());
    });
  });

  group('失敗路徑', () {
    test('資料層失敗時進入 error 狀態', () async {
      stubProduct(999, const Failure(message: '找不到資料', code: '404'));
      final container = containerWith();
      keepAlive(container, productDetailProvider(999));

      await expectLater(
        container.read(productDetailProvider(999).future),
        throwsA(anything),
      );

      expect(container.read(productDetailProvider(999)).hasError, isTrue);
    });

    test('錯誤訊息經 productErrorMessage 還原成資料層給的中文', () async {
      // provider 以 `Exception(中文訊息)` 表達失敗，UI 靠 productErrorMessage
      // 去掉 `Exception: ` 前綴。兩邊的約定在這裡一起驗，
      // 任一邊改掉都會紅 —— 否則使用者會看到「Exception: 找不到資料」。
      stubProduct(999, const Failure(message: '找不到資料', code: '404'));
      final container = containerWith();
      keepAlive(container, productDetailProvider(999));

      await expectLater(
        container.read(productDetailProvider(999).future),
        throwsA(anything),
      );

      final error = container.read(productDetailProvider(999)).error!;
      expect(productErrorMessage(error), '找不到資料');
    });

    test('不同的失敗訊息各自傳到 UI', () async {
      stubProduct(1, const Failure(message: '網路連線異常，請檢查網路狀態'));
      final container = containerWith();
      keepAlive(container, productDetailProvider(1));

      await expectLater(
        container.read(productDetailProvider(1).future),
        throwsA(anything),
      );

      expect(
        productErrorMessage(container.read(productDetailProvider(1)).error!),
        '網路連線異常，請檢查網路狀態',
      );
    });
  });

  group('重試', () {
    test('invalidate 後會重新向 API 取得，不沿用舊資料', () async {
      // 規格要求詳情頁一律重打 API，不沿用列表已有的資料。
      stubProduct(1, Success(buildProduct(id: 1, title: '舊標題')));
      final container = containerWith();
      keepAlive(container, productDetailProvider(1));

      expect(
        (await container.read(productDetailProvider(1).future)).title,
        '舊標題',
      );

      stubProduct(1, Success(buildProduct(id: 1, title: '新標題')));
      container.invalidate(productDetailProvider(1));

      expect(
        (await container.read(productDetailProvider(1).future)).title,
        '新標題',
      );
      verify(() => service.getProduct(1, cancelToken: any(named: 'cancelToken')))
          .called(2);
    });

    test('先失敗後成功，狀態要能從 error 回到 data', () async {
      stubProduct(1, const Failure(message: '網路連線異常，請檢查網路狀態'));
      final container = containerWith();
      keepAlive(container, productDetailProvider(1));

      await expectLater(
        container.read(productDetailProvider(1).future),
        throwsA(anything),
      );
      expect(container.read(productDetailProvider(1)).hasError, isTrue);

      stubProduct(1, Success(buildProduct(id: 1, title: '重試成功')));
      container.invalidate(productDetailProvider(1));

      expect(
        (await container.read(productDetailProvider(1).future)).title,
        '重試成功',
      );
      expect(container.read(productDetailProvider(1)).hasError, isFalse);
    });
  });
}
