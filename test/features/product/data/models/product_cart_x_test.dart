import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_cart_x.dart';

import '../../../../helpers/product_fixtures.dart';

void main() {
  group('Product.toCartItem', () {
    test('帶出商品快照，數量 1 且預設勾選', () {
      final item = Product.fromJson(productJson(id: 7, title: '洗面乳')).toCartItem();

      expect(item.productId, 7);
      expect(item.title, '洗面乳');
      expect(item.quantity, 1);
      expect(item.selected, isTrue);
    });

    test('單價取折扣後價格並 round 到分', () {
      // price 9.99、discountPercentage 10.48 → 8.9427... → 8.94
      final item = Product.fromJson(productJson()).toCartItem();

      expect(item.unitPrice, 8.94);
      expect(item.originalPrice, 9.99);
      expect(item.hasDiscount, isTrue);
    });

    test('沒有折扣時單價等於原價', () {
      final item =
          Product.fromJson(productJson(discountPercentage: 0)).toCartItem();

      expect(item.unitPrice, 9.99);
      expect(item.hasDiscount, isFalse);
    });

    test('庫存直接帶入當上限依據', () {
      final item = Product.fromJson(productJson(stock: 5)).toCartItem();

      expect(item.stockLimit, 5);
      expect(item.maxQuantity, 5);
    });
  });
}
