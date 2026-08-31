/// 運費政策：固定運費 + 滿額免運。
///
/// 做成 model 而不是兩個裸常數，是為了讓 `CartSummary.from` 的測試能注入不同政策，
/// 不必把 60 / 1,000 這兩個數字綁死在計算邏輯裡。
///
/// 刻意不寫 `fromJson` / `toJson`：這不是後端回傳的資料，寫了就是死碼
/// —— 判準與 `ProductQuery` 相同。
class ShippingPolicy {
  /// 運費。
  final double fee;

  /// 免運門檻，比較對象是**優惠券折抵前**的小計。
  final double freeThreshold;

  const ShippingPolicy({required this.fee, required this.freeThreshold});

  /// App 實際使用的政策：運費 NT$60，滿 NT$1,000 免運。
  static const ShippingPolicy standard =
      ShippingPolicy(fee: 60, freeThreshold: 1000);

  ShippingPolicy copyWith({double? fee, double? freeThreshold}) {
    return ShippingPolicy(
      fee: fee ?? this.fee,
      freeThreshold: freeThreshold ?? this.freeThreshold,
    );
  }
}
