import 'package:flutter_test/flutter_test.dart';

import '../../helpers/cart_fixtures.dart';

void main() {
  group('CartItem.lineTotal', () {
    test('單價乘數量', () {
      expect(cartItem(unitPrice: 8.94, quantity: 3).lineTotal, 26.82);
    });

    test('浮點乘法的尾差不會外洩', () {
      // 8.94 * 7 = 62.580000000000005，不 round 的話畫面會出現差一分錢。
      expect(cartItem(unitPrice: 8.94, quantity: 7).lineTotal, 62.58);
    });
  });

  group('CartItem.maxQuantity', () {
    test('庫存小於 99 時上限是庫存', () {
      expect(cartItem(stockLimit: 5).maxQuantity, 5);
    });

    test('庫存大於 99 時上限是 99', () {
      expect(cartItem(stockLimit: 300).maxQuantity, 99);
    });

    test('庫存恰好 99 時上限是 99', () {
      expect(cartItem(stockLimit: 99).maxQuantity, 99);
    });
  });

  group('CartItem.hasDiscount', () {
    test('原價高於單價時有折扣', () {
      expect(cartItem(unitPrice: 8.94, originalPrice: 9.99).hasDiscount, isTrue);
    });

    test('原價等於單價時沒有折扣', () {
      expect(cartItem(unitPrice: 9.99, originalPrice: 9.99).hasDiscount, isFalse);
    });
  });
}
