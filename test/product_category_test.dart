import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_category.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_category_label.dart';

void main() {
  group('ProductCategory.fromJson', () {
    test('解析單一元素', () {
      final category = ProductCategory.fromJson(const {
        'slug': 'beauty',
        'name': 'Beauty',
        'url': 'https://dummyjson.com/products/category/beauty',
      });

      expect(category.slug, 'beauty');
      expect(category.name, 'Beauty');
      expect(category.url, 'https://dummyjson.com/products/category/beauty');
    });

    test('toJson 與 fromJson 對稱', () {
      const category = ProductCategory(
        slug: 'tops',
        name: 'Tops',
        url: 'https://dummyjson.com/products/category/tops',
      );

      final restored = ProductCategory.fromJson(category.toJson());

      expect(restored.slug, category.slug);
      expect(restored.name, category.name);
      expect(restored.url, category.url);
    });

    test('欄位缺失時拋出，由資料層轉成 Failure', () {
      expect(
        () => ProductCategory.fromJson(const {'slug': 'beauty'}),
        throwsA(isA<TypeError>()),
      );
    });
  });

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
