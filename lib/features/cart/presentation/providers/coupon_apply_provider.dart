import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/data/services/coupon_local_service.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

/// 券碼套用的協調層。狀態是**目前的錯誤訊息**，`null` 代表沒有錯誤。
///
/// 為什麼需要這一層：套用券碼要「查 service → 成功寫進購物車 → 失敗顯示訊息」。
/// 頁面不得直接呼叫 service，而 `CartNotifier` 住在 `shared/`、
/// 不得反向 import 這個 feature 的 service。放在這裡兩個方向都合規。
///
/// 狀態型別刻意是 `String?` 而不是 `Result` —— 規範禁止把 `Result` 暴露給 UI。
class CouponApplyNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  /// 驗證並套用券碼。
  ///
  /// **不驗證使用門檻** —— 門檻由 `CartSummary` 判斷。這裡只確認券碼存在，
  /// 因此「套用」永遠只有一條路徑，不會出現「套用時可用、調整勾選後不可用」
  /// 的雙重規則。
  Future<void> apply(String code) async {
    if (code.trim().isEmpty) {
      state = '請輸入優惠券代碼';
      return;
    }

    // 大小寫與前後空白的正規化是資料層的職責，這裡原封不動傳過去。
    final result = await ref.read(couponLocalServiceProvider).findByCode(code);

    state = result.fold(
      onSuccess: (coupon) {
        ref.read(cartProvider.notifier).applyCoupon(coupon);
        return null;
      },
      onFailure: (message, _) => message,
    );
  }

  /// 清掉錯誤訊息。使用者移除券或重新輸入時呼叫。
  void clearError() {
    state = null;
  }
}

final couponApplyProvider =
    NotifierProvider.autoDispose<CouponApplyNotifier, String?>(
  CouponApplyNotifier.new,
);
