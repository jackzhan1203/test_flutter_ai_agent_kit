import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_category_label.dart';

void main() {
  group('productCategoryLabel', () {
    test('已收錄的 slug 轉成中文', () {
      expect(productCategoryLabel('beauty'), '美妝');
      expect(productCategoryLabel('womens-watches'), '女錶');
      expect(productCategoryLabel('kitchen-accessories'), '廚房用品');
    });

    test('未收錄的 slug 退回後端英文名', () {
      expect(
        productCategoryLabel('brand-new-category', fallbackName: 'Brand New'),
        'Brand New',
      );
    });

    test('連英文名都沒有時退回 slug 本身，不顯示空白', () {
      expect(productCategoryLabel('brand-new-category'), 'brand-new-category');
      expect(
        productCategoryLabel('brand-new-category', fallbackName: ''),
        'brand-new-category',
      );
    });
  });
}
