import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_dimensions.dart';

void main() {
  group('ProductDimensions.fromJson', () {
    test('三個維度各自對位，不會錯置', () {
      // 詳情頁顯示「寬 × 高 × 深」，錯置了畫面照樣渲染，只有數字悄悄變錯。
      final dimensions = ProductDimensions.fromJson(const {
        'width': 15.14,
        'height': 13.08,
        'depth': 22.99,
      });

      expect(dimensions.width, 15.14);
      expect(dimensions.height, 13.08);
      expect(dimensions.depth, 22.99);
    });

    test('整數尺寸轉成 double', () {
      final dimensions = ProductDimensions.fromJson(const {
        'width': 15,
        'height': 13,
        'depth': 23,
      });

      expect(dimensions.width, 15.0);
      expect(dimensions.height, 13.0);
      expect(dimensions.depth, 23.0);
    });

    test('欄位缺失時拋出，由資料層轉成 Failure', () {
      expect(
        () => ProductDimensions.fromJson(const {'width': 15.14}),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('ProductDimensions.toJson', () {
    test('與 fromJson 對稱', () {
      const original = ProductDimensions(
        width: 15.14,
        height: 13.08,
        depth: 22.99,
      );

      final restored = ProductDimensions.fromJson(original.toJson());

      expect(restored.width, original.width);
      expect(restored.height, original.height);
      expect(restored.depth, original.depth);
    });
  });
}
