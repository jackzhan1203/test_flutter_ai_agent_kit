import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_category.dart';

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
}
