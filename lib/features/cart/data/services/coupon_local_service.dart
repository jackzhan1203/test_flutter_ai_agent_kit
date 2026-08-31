import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 可用的優惠券清單。
///
/// 這五張刻意涵蓋所有計算分支：無門檻／有門檻／高門檻（驗證未達門檻的顯示）／
/// 百分比無上限／百分比有上限。
///
// TODO: 後端完成後改為呼叫 API，本清單移除
const List<Coupon> _coupons = [
  Coupon(
    code: 'SAVE50',
    label: '全站折 NT\$50',
    type: CouponType.fixedAmount,
    value: 50,
    minSpend: 0,
  ),
  Coupon(
    code: 'SAVE100',
    label: '滿 NT\$1,000 折 NT\$100',
    type: CouponType.fixedAmount,
    value: 100,
    minSpend: 1000,
  ),
  Coupon(
    code: 'BIGSPEND',
    label: '滿 NT\$5,000 折 NT\$500',
    type: CouponType.fixedAmount,
    value: 500,
    minSpend: 5000,
  ),
  Coupon(
    code: 'PCT10',
    label: '全站 9 折',
    type: CouponType.percentage,
    value: 10,
    minSpend: 0,
  ),
  Coupon(
    code: 'PCT15',
    label: '滿 NT\$500 打 85 折（最高折 NT\$300）',
    type: CouponType.percentage,
    value: 15,
    minSpend: 500,
    maxDiscount: 300,
  ),
];

/// 優惠券資料層。
///
/// 只負責回答「有沒有這個券碼」。**門檻是否滿足不在這裡判斷** ——
/// 那需要知道購物車小計，而 service 不持有任何業務狀態。
/// 門檻由 `CartSummary.from` 處理。
class CouponLocalService {
  const CouponLocalService();

  /// 依券碼查優惠券。查不到回 [Failure]，訊息可直接顯示給使用者。
  ///
  /// 比對前先去空白並轉大寫 —— 使用者手打難免有大小寫與前後空白的差異。
  Future<Result<Coupon>> findByCode(String code) async {
    final normalized = code.trim().toUpperCase();

    for (final coupon in _coupons) {
      if (coupon.code == normalized) return Success(coupon);
    }

    return const Failure<Coupon>(message: '無此優惠券代碼');
  }
}

final couponLocalServiceProvider = Provider<CouponLocalService>((ref) {
  return const CouponLocalService();
});
