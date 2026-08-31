import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/data/services/coupon_local_service.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/providers/coupon_apply_provider.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/provider_container.dart';

class MockCouponLocalService extends Mock implements CouponLocalService {}

void main() {
  late MockCouponLocalService service;
  late ProviderContainer container;

  setUp(() {
    service = MockCouponLocalService();
    container = createContainer(
      overrides: [couponLocalServiceProvider.overrideWithValue(service)],
    );
    // couponApplyProvider 是 autoDispose，await 期間沒有監聽者會被回收。
    keepAlive(container, couponApplyProvider);
  });

  CouponApplyNotifier notifier() =>
      container.read(couponApplyProvider.notifier);

  String? error() => container.read(couponApplyProvider);

  Coupon? appliedCoupon() => container.read(cartProvider).appliedCoupon;

  group('券碼為空', () {
    test('回報「請輸入優惠券代碼」', () async {
      await notifier().apply('');

      expect(error(), '請輸入優惠券代碼');
    });

    test('只有空白也算空', () async {
      await notifier().apply('   ');

      expect(error(), '請輸入優惠券代碼');
    });

    test('完全不呼叫資料層', () async {
      await notifier().apply('');

      verifyNever(() => service.findByCode(any()));
    });
  });

  group('券碼有效', () {
    setUp(() {
      when(() => service.findByCode(any()))
          .thenAnswer((_) async => const Success(fixedCoupon));
    });

    test('券進入購物車狀態', () async {
      await notifier().apply('SAVE100');

      expect(appliedCoupon()?.code, 'SAVE100');
    });

    test('錯誤訊息清成 null', () async {
      await notifier().apply('SAVE100');

      expect(error(), isNull);
    });

    test('原封不動把使用者輸入交給資料層正規化', () async {
      await notifier().apply('  save100 ');

      verify(() => service.findByCode('  save100 ')).called(1);
    });
  });

  group('券碼無效', () {
    setUp(() {
      when(() => service.findByCode(any())).thenAnswer(
        (_) async => const Failure<Coupon>(message: '無此優惠券代碼'),
      );
    });

    test('錯誤訊息來自資料層', () async {
      await notifier().apply('NOPE');

      expect(error(), '無此優惠券代碼');
    });

    test('券沒有進入購物車', () async {
      await notifier().apply('NOPE');

      expect(appliedCoupon(), isNull);
    });
  });

  group('clearError', () {
    test('把錯誤清成 null', () async {
      await notifier().apply('');
      expect(error(), isNotNull);

      notifier().clearError();

      expect(error(), isNull);
    });
  });
}
