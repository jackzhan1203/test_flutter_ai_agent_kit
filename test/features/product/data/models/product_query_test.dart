import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_query.dart';

/// `ProductQuery` 是 `productListProvider` 的 family key。
///
/// 值比較若壞掉，每次 widget rebuild 都會產生新 key、建新 provider、
/// 無限重打 API —— 而 `flutter analyze` 抓不到、肉眼也難察覺。
/// 這幾條斷言就是為了守住這件事。
void main() {
  group('ProductQuery 的值比較', () {
    test('欄位相同的兩個實例相等，且 hashCode 一致', () {
      const a = ProductQuery(keyword: 'phone');
      const b = ProductQuery(keyword: 'phone');

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('分類相同時相等', () {
      const a = ProductQuery(categorySlug: 'beauty');
      const b = ProductQuery(categorySlug: 'beauty');

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('關鍵字不同則不相等', () {
      expect(
        const ProductQuery(keyword: 'phone'),
        isNot(equals(const ProductQuery(keyword: 'laptop'))),
      );
    });

    test('分類不同則不相等', () {
      expect(
        const ProductQuery(categorySlug: 'beauty'),
        isNot(equals(const ProductQuery(categorySlug: 'tops'))),
      );
    });

    test('空條件不等於有分類的條件', () {
      expect(
        const ProductQuery(),
        isNot(equals(const ProductQuery(categorySlug: 'beauty'))),
      );
    });

    test('可以當 Map key 與 Set 元素使用', () {
      // 刻意加入兩個相等的實例（不用 set literal，那會被 lint 當成筆誤）。
      final set = <ProductQuery>{}
        ..add(const ProductQuery(keyword: 'phone'))
        ..add(const ProductQuery(keyword: 'phone'))
        ..add(const ProductQuery(categorySlug: 'beauty'));

      expect(set.length, 2);
    });
  });

  group('ProductQuery 的預設值與衍生欄位', () {
    test('預設是無關鍵字、無分類', () {
      const query = ProductQuery();

      expect(query.keyword, '');
      expect(query.categorySlug, isNull);
      expect(query.hasKeyword, isFalse);
    });

    test('有關鍵字時 hasKeyword 為真', () {
      expect(const ProductQuery(keyword: 'phone').hasKeyword, isTrue);
    });
  });

  group('ProductQuery.copyWith', () {
    test('不傳參數時各欄位不變', () {
      const query = ProductQuery(keyword: 'phone', categorySlug: 'beauty');

      expect(query.copyWith(), equals(query));
    });

    test('clearCategorySlug 才能把分類清成 null', () {
      const query = ProductQuery(categorySlug: 'beauty');

      expect(query.copyWith(categorySlug: null).categorySlug, 'beauty');
      expect(query.copyWith(clearCategorySlug: true).categorySlug, isNull);
    });
  });
}
