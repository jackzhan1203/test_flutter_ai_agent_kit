import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_query.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_query_provider.dart';

import '../../../../helpers/provider_container.dart';

/// debounce 是 400ms。等超過它才看得到條件真的生效。
const Duration _afterDebounce = Duration(milliseconds: 500);

/// 還在 debounce 期間，用來確認條件「尚未」生效。
const Duration _withinDebounce = Duration(milliseconds: 200);

/// `ProductQueryNotifier` 是**互斥規則的唯一守門人** ——
/// 每個 setter 都建立全新的 [ProductQuery] 而不是 `copyWith`，
/// 因此不論 UI 從哪個入口呼叫，都組不出「同時有關鍵字與分類」的非法條件
/// （後端沒有這種端點）。這裡把互斥與 debounce 兩件事逐條釘住。
void main() {
  late ProviderContainer container;

  setUp(() {
    container = createContainer();
    keepAlive(container, productQueryProvider);
  });

  /// 目前的查詢條件。
  ProductQuery query() => container.read(productQueryProvider);

  /// 操作查詢條件的 notifier。
  ProductQueryNotifier notifier() =>
      container.read(productQueryProvider.notifier);

  group('初始狀態', () {
    test('預設是無關鍵字、無分類', () {
      expect(query(), const ProductQuery());
      expect(query().hasKeyword, isFalse);
      expect(query().categorySlug, isNull);
    });
  });

  group('setKeyword 的 debounce', () {
    test('剛輸入時條件還沒變', () async {
      notifier().setKeyword('phone');
      await Future<void>.delayed(_withinDebounce);

      expect(query().keyword, '');
    });

    test('停止輸入超過 debounce 後才生效', () async {
      notifier().setKeyword('phone');
      await Future<void>.delayed(_afterDebounce);

      expect(query().keyword, 'phone');
    });

    test('連續輸入只有最後一次生效', () async {
      // 每打一個字就打一次 API 是這個 App 最容易犯的效能問題。
      for (final text in ['p', 'ph', 'pho', 'phon', 'phone']) {
        notifier().setKeyword(text);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }

      expect(query().keyword, '', reason: '打字期間不該有任何一次生效');

      await Future<void>.delayed(_afterDebounce);

      expect(query().keyword, 'phone');
    });

    test('關鍵字前後的空白會被去掉', () {
      notifier().submitKeyword('  phone  ');

      expect(query().keyword, 'phone');
    });

    test('只有空白的關鍵字等同於沒有關鍵字', () {
      notifier().submitKeyword('   ');

      expect(query().keyword, '');
      expect(query().hasKeyword, isFalse);
    });
  });

  group('submitKeyword 不等 debounce', () {
    test('按下送出鍵立即生效', () {
      notifier().submitKeyword('phone');

      expect(query().keyword, 'phone');
    });

    test('會取消還沒觸發的 debounce，不會事後被蓋回去', () async {
      notifier().setKeyword('pho');
      notifier().submitKeyword('phone');

      expect(query().keyword, 'phone');

      await Future<void>.delayed(_afterDebounce);

      expect(query().keyword, 'phone', reason: '舊的 debounce 不該在稍後把條件蓋掉');
    });
  });

  group('selectCategory', () {
    test('立即生效，不等 debounce', () {
      notifier().selectCategory('beauty');

      expect(query().categorySlug, 'beauty');
    });

    test('傳 null 代表「全部」', () {
      notifier().selectCategory('beauty');
      notifier().selectCategory(null);

      expect(query().categorySlug, isNull);
    });

    test('會取消還沒觸發的 debounce', () async {
      // 不取消的話，400ms 後才觸發的舊關鍵字會把剛選的分類蓋掉 ——
      // 使用者會看到自己選的分類莫名其妙跳回搜尋結果。
      notifier().setKeyword('phone');
      notifier().selectCategory('beauty');

      await Future<void>.delayed(_afterDebounce);

      expect(query().categorySlug, 'beauty');
      expect(query().keyword, '');
    });
  });

  group('關鍵字與分類互斥', () {
    test('選分類會清掉關鍵字', () {
      notifier().submitKeyword('phone');
      notifier().selectCategory('beauty');

      expect(query().categorySlug, 'beauty');
      expect(query().keyword, '');
    });

    test('輸入關鍵字會清掉分類', () {
      notifier().selectCategory('beauty');
      notifier().submitKeyword('phone');

      expect(query().keyword, 'phone');
      expect(query().categorySlug, isNull);
    });

    test('debounce 觸發的關鍵字同樣會清掉分類', () async {
      notifier().selectCategory('beauty');
      notifier().setKeyword('phone');

      await Future<void>.delayed(_afterDebounce);

      expect(query().keyword, 'phone');
      expect(query().categorySlug, isNull);
    });

    test('反覆切換都不會組出同時有兩者的非法條件', () {
      notifier().submitKeyword('phone');
      notifier().selectCategory('beauty');
      notifier().submitKeyword('laptop');
      notifier().selectCategory('tops');

      expect(query().categorySlug, 'tops');
      expect(query().keyword, '');
    });
  });

  group('clear', () {
    test('回到全部商品', () {
      notifier().selectCategory('beauty');
      notifier().clear();

      expect(query(), const ProductQuery());
    });

    test('會取消還沒觸發的 debounce', () async {
      notifier().setKeyword('phone');
      notifier().clear();

      await Future<void>.delayed(_afterDebounce);

      expect(query(), const ProductQuery());
    });
  });

  group('狀態變化的通知', () {
    test('條件真的改變時才通知監聽者', () {
      final states = <ProductQuery>[];
      container.listen(
        productQueryProvider,
        (previous, next) => states.add(next),
      );

      notifier().submitKeyword('phone');
      notifier().selectCategory('beauty');

      expect(states, [
        const ProductQuery(keyword: 'phone'),
        const ProductQuery(categorySlug: 'beauty'),
      ]);
    });

    test('設成相同的條件不會重複通知', () {
      // ProductQuery 有值比較，Riverpod 判定相等就不通知；
      // 少了它每次都會建新的 family key、重打一次 API。
      notifier().submitKeyword('phone');

      final states = <ProductQuery>[];
      container.listen(
        productQueryProvider,
        (previous, next) => states.add(next),
      );

      notifier().submitKeyword('phone');

      expect(states, isEmpty);
    });
  });
}
