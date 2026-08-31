import 'dart:math';

import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/money.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/shipping_policy.dart';

/// 券已套用但當下不生效的原因。
///
/// 刻意不在不生效時移除券：使用者把商品勾回來，券就自動恢復生效，
/// 不必重新輸入券碼。畫面依這個值顯示「還需多少」或「請先勾選商品」。
enum CouponIssue { belowMinSpend, noSelectedItems }

/// 購物車的金額明細。
///
/// 由 [CartSummary.from] 這個**純函式**算出：不碰 provider、不碰 `BuildContext`，
/// 輸入輸出都是值，因此可以直接單元測試每一條邊界。
///
/// 刻意不寫 `copyWith` / `fromJson` / `toJson` —— 它是計算結果，
/// 「只改其中一個欄位」沒有語意，寫了就是死碼。
class CartSummary {
  /// 勾選項目的總件數，結帳鈕顯示「去結帳(3)」用。
  final int selectedQuantity;

  /// 勾選項目的金額加總，**未扣任何折抵**。
  final double subtotal;

  /// 券的實際折抵金額。券已套用但不生效時是 0，原因見 [couponIssue]。
  final double couponDiscount;

  /// 原始運費。沒有勾選任何項目時是 0。
  final double shippingFee;

  /// 運費折抵。滿額免運時等於 [shippingFee]。
  final double shippingDiscount;

  final double total;

  final CouponIssue? couponIssue;

  const CartSummary({
    required this.selectedQuantity,
    required this.subtotal,
    required this.couponDiscount,
    required this.shippingFee,
    required this.shippingDiscount,
    required this.total,
    this.couponIssue,
  });

  /// 依勾選項目、已套用的券與運費政策算出全部金額。
  ///
  /// 順序：小計 → 券折抵 → 運費 → 總計。
  ///
  /// **免運門檻看的是券折抵「前」的小計**，券與運費因此完全解耦：
  /// 兩條規則可各自單獨測試，使用者也不會遇到「套了券反而失去免運、
  /// 結果只省到幾十元」的情況。
  ///
  /// [couponDiscount] 恆 ≤ [subtotal]、[shippingDiscount] 恆 ≤ [shippingFee]，
  /// 所以 [total] 不可能為負 —— 這是結構保證，不靠 clamp 補救。
  factory CartSummary.from({
    required List<CartItem> items,
    required Coupon? coupon,
    ShippingPolicy policy = ShippingPolicy.standard,
  }) {
    final selected = items.where((e) => e.selected);

    final selectedQuantity = selected.fold<int>(0, (sum, e) => sum + e.quantity);
    final subtotal =
        roundToCents(selected.fold<double>(0, (sum, e) => sum + e.lineTotal));

    final (couponDiscount, couponIssue) = _couponDiscountOf(coupon, subtotal);

    // 沒有可結帳的項目時不顯示運費 —— 空的訂單不該收運費。
    final shippingFee = subtotal == 0 ? 0.0 : policy.fee;
    final shippingDiscount =
        subtotal >= policy.freeThreshold ? shippingFee : 0.0;

    return CartSummary(
      selectedQuantity: selectedQuantity,
      subtotal: subtotal,
      couponDiscount: couponDiscount,
      shippingFee: shippingFee,
      shippingDiscount: shippingDiscount,
      total: roundToCents(
        subtotal - couponDiscount + shippingFee - shippingDiscount,
      ),
      couponIssue: couponIssue,
    );
  }
}

/// 算券的實際折抵金額，並回報「已套用卻不生效」的原因。
///
/// 回傳 `(折抵金額, 不生效原因)`；正常生效時原因是 `null`。
(double, CouponIssue?) _couponDiscountOf(Coupon? coupon, double subtotal) {
  if (coupon == null) return (0, null);
  if (subtotal == 0) return (0, CouponIssue.noSelectedItems);
  if (subtotal < coupon.minSpend) return (0, CouponIssue.belowMinSpend);

  final raw = switch (coupon.type) {
    CouponType.fixedAmount => coupon.value,
    CouponType.percentage => subtotal * coupon.value / 100,
  };

  final maxDiscount = coupon.maxDiscount;
  final capped = maxDiscount == null ? raw : min(raw, maxDiscount);

  // 折抵不得超過小計 —— 這一行是 total 不會變成負數的保證。
  return (roundToCents(min(capped, subtotal)), null);
}
