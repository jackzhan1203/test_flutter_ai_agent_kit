import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/paged_products.dart';

import '../../../../helpers/product_fixtures.dart';

/// 列表、搜尋、分類三個端點回的都是這個結構，因此它是全 App 最常走的解析路徑。
Map<String, dynamic> _pagedJson({
  List<Map<String, dynamic>>? products,
  int total = 1,
  int skip = 0,
  int limit = 20,
}) {
  return {
    'products': products ?? [productJson()],
    'total': total,
    'skip': skip,
    'limit': limit,
  };
}

void main() {
  group('PagedProducts.fromJson', () {
    test('解析商品清單與分頁欄位', () {
      final paged = PagedProducts.fromJson(
        _pagedJson(total: 194, skip: 20, limit: 20),
      );

      expect(paged.products, hasLength(1));
      expect(paged.products.single.title, '測試商品');
      expect(paged.total, 194);
      expect(paged.skip, 20);
      expect(paged.limit, 20);
    });

    test('products 為空陣列時是空清單，不是 null', () {
      final paged = PagedProducts.fromJson(
        _pagedJson(products: const [], total: 0),
      );

      expect(paged.products, isEmpty);
      expect(paged.total, 0);
    });

    test('products 欄位缺失時退回空清單', () {
      final json = _pagedJson()..remove('products');

      expect(PagedProducts.fromJson(json).products, isEmpty);
    });

    test('多筆商品保持後端給的順序', () {
      // 分頁追加是直接接在尾端，順序錯了畫面就會跳來跳去。
      final paged = PagedProducts.fromJson(
        _pagedJson(
          products: [
            productJson(id: 1, title: '商品 1'),
            productJson(id: 2, title: '商品 2'),
            productJson(id: 3, title: '商品 3'),
          ],
          total: 3,
        ),
      );

      expect(paged.products.map((e) => e.id), [1, 2, 3]);
    });

    test('分頁欄位缺失時拋出，由資料層轉成 Failure', () {
      // total 決定 hasMore；缺了它寧可失敗，也不要靜默當成 0 而永遠載不到下一頁。
      final json = _pagedJson()..remove('total');

      expect(() => PagedProducts.fromJson(json), throwsA(isA<TypeError>()));
    });
  });

  group('PagedProducts.toJson', () {
    test('與 fromJson 對稱', () {
      final original = PagedProducts.fromJson(_pagedJson(total: 194, skip: 20));

      final restored = PagedProducts.fromJson(original.toJson());

      expect(restored.total, 194);
      expect(restored.skip, 20);
      expect(restored.limit, original.limit);
      expect(restored.products.single.id, original.products.single.id);
    });
  });
}
