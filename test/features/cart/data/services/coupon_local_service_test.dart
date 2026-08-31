import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/data/services/coupon_local_service.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

void main() {
  const service = CouponLocalService();

  group('findByCode 找到券', () {
    test('固定金額券帶回門檻與折抵金額', () async {
      final result = await service.findByCode('SAVE100');
      final coupon = result.dataOrNull;

      expect(coupon, isNotNull);
      expect(coupon!.type, CouponType.fixedAmount);
      expect(coupon.value, 100);
      expect(coupon.minSpend, 1000);
    });

    test('百分比券帶回折抵上限', () async {
      final coupon = (await service.findByCode('PCT15')).dataOrNull;

      expect(coupon!.type, CouponType.percentage);
      expect(coupon.value, 15);
      expect(coupon.maxDiscount, 300);
    });

    test('小寫券碼一樣找得到', () async {
      expect((await service.findByCode('save100')).isSuccess, isTrue);
    });

    test('前後有空白一樣找得到', () async {
      expect((await service.findByCode('  SAVE100  ')).isSuccess, isTrue);
    });
  });

  group('findByCode 找不到券', () {
    test('回 Failure 且訊息是繁中的「無此優惠券代碼」', () async {
      final result = await service.findByCode('NOPE');

      expect(result.isSuccess, isFalse);
      expect(
        result.fold(onSuccess: (_) => '', onFailure: (message, _) => message),
        '無此優惠券代碼',
      );
    });

    test('空字串也是找不到，不拋例外', () async {
      expect((await service.findByCode('')).isSuccess, isFalse);
    });
  });
}
