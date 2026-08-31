import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 購物車狀態。
///
/// 只存在記憶體，App 重啟即清空 —— 這是規格明確的決定，不是疏漏。
///
/// 形狀比照 `ProductQuery`：狀態類別給預設值以表達「初始狀態」，
/// 刻意不寫 `fromJson` / `toJson`（沒有 JSON 對應，寫了就是死碼），
/// 也不寫 `==`（不當 family key，沒有值比較的需求）。
class CartState {
  final List<CartItem> items;

  /// 已套用的優惠券；`null` 代表沒有套用。
  ///
  /// **券是否生效不看這裡** —— 門檻可能因為使用者調整勾選而不再滿足，
  /// 那時券仍留在這裡，但 `CartSummary.couponDiscount` 會是 0。
  final Coupon? appliedCoupon;

  const CartState({this.items = const [], this.appliedCoupon});

  /// [clearCoupon] 為真時把券清成 `null`。
  ///
  /// `?? this.appliedCoupon` 的寫法無法表達「設回 null」（傳 null 會被當成不修改），
  /// 所以需要這個旗標 —— 專案既有作法見 `ProductQuery.clearCategorySlug`。
  CartState copyWith({
    List<CartItem>? items,
    Coupon? appliedCoupon,
    bool clearCoupon = false,
  }) {
    return CartState(
      items: items ?? this.items,
      appliedCoupon:
          clearCoupon ? null : (appliedCoupon ?? this.appliedCoupon),
    );
  }
}
