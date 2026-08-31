import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

Map<String, dynamic> couponJson({
  String code = 'SAVE100',
  String type = 'fixedAmount',
  num value = 100,
  num minSpend = 1000,
  num? maxDiscount,
}) {
  return {
    'code': code,
    'label': '滿 NT\$1,000 折 NT\$100',
    'type': type,
    'value': value,
    'minSpend': minSpend,
    'maxDiscount': maxDiscount,
  };
}

void main() {
  group('Coupon.fromJson', () {
    test('解析固定金額券', () {
      final coupon = Coupon.fromJson(couponJson());

      expect(coupon.code, 'SAVE100');
      expect(coupon.type, CouponType.fixedAmount);
      expect(coupon.value, 100);
      expect(coupon.minSpend, 1000);
      expect(coupon.maxDiscount, isNull);
    });

    test('解析百分比券的折抵上限', () {
      final coupon = Coupon.fromJson(
        couponJson(type: 'percentage', value: 15, minSpend: 500, maxDiscount: 300),
      );

      expect(coupon.type, CouponType.percentage);
      expect(coupon.maxDiscount, 300);
    });

    test('JSON 數字是整數時仍轉成 double', () {
      final coupon = Coupon.fromJson(couponJson(value: 100, minSpend: 1000));

      expect(coupon.value, isA<double>());
      expect(coupon.minSpend, isA<double>());
    });

    test('type 是未知值時落到 fixedAmount 而不是解析失敗', () {
      final coupon = Coupon.fromJson(couponJson(type: 'buyOneGetOne'));

      expect(coupon.type, CouponType.fixedAmount);
    });

    test('minSpend 欄位缺失時視為無門檻', () {
      final json = couponJson()..remove('minSpend');

      expect(Coupon.fromJson(json).minSpend, 0);
    });
  });

  group('Coupon.toJson', () {
    test('與 fromJson 對稱，往返後欄位不變', () {
      final json = couponJson(
        type: 'percentage',
        value: 15,
        minSpend: 500,
        maxDiscount: 300,
      );
      final restored = Coupon.fromJson(Coupon.fromJson(json).toJson());

      expect(restored.code, 'SAVE100');
      expect(restored.type, CouponType.percentage);
      expect(restored.value, 15);
      expect(restored.minSpend, 500);
      expect(restored.maxDiscount, 300);
    });
  });
}
