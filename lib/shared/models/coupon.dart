/// 優惠券的折抵方式。
enum CouponType { fixedAmount, percentage }

/// 未知的型別字串一律落到 [CouponType.fixedAmount]，不拋例外 ——
/// 判準與 `Product` 的 `availabilityStatus` 相同：後端新增型別時不該讓解析整個失敗。
/// 選 fixedAmount 是最保守的解讀（折抵金額就是 value，不會意外折掉一個百分比）。
CouponType _typeFrom(String? raw) => switch (raw) {
      'percentage' => CouponType.percentage,
      _ => CouponType.fixedAmount,
    };

String _typeTo(CouponType type) => switch (type) {
      CouponType.fixedAmount => 'fixedAmount',
      CouponType.percentage => 'percentage',
    };

/// 優惠券。
///
/// **券不知道購物車小計** —— 門檻是否滿足、實際折抵多少由 `CartSummary.from` 判斷。
/// 這裡只描述券本身的規則。
class Coupon {
  /// 券碼，一律大寫儲存。使用者輸入的字串在資料層比對前會 trim 並轉大寫。
  final String code;

  /// 顯示給使用者的繁中說明，如「滿 NT$1,000 折 NT$100」。
  final String label;

  final CouponType type;

  /// [CouponType.fixedAmount] 時是折抵金額；
  /// [CouponType.percentage] 時是折扣百分比（`15` 表示折 15%）。
  final double value;

  /// 使用門檻，比較對象是**優惠券折抵前**的小計。`0` 代表無門檻。
  final double minSpend;

  /// 折抵上限，僅 [CouponType.percentage] 使用。`null` 代表無上限。
  final double? maxDiscount;

  const Coupon({
    required this.code,
    required this.label,
    required this.type,
    required this.value,
    required this.minSpend,
    this.maxDiscount,
  });

  factory Coupon.fromJson(Map<String, dynamic> json) {
    return Coupon(
      code: json['code'] as String,
      label: json['label'] as String,
      type: _typeFrom(json['type'] as String?),
      // JSON 數字欄位可能是 int 或 double，統一轉成 double。
      value: (json['value'] as num).toDouble(),
      minSpend: (json['minSpend'] as num?)?.toDouble() ?? 0,
      maxDiscount: (json['maxDiscount'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'label': label,
        'type': _typeTo(type),
        'value': value,
        'minSpend': minSpend,
        'maxDiscount': maxDiscount,
      };

  Coupon copyWith({
    String? code,
    String? label,
    CouponType? type,
    double? value,
    double? minSpend,
    double? maxDiscount,
  }) {
    return Coupon(
      code: code ?? this.code,
      label: label ?? this.label,
      type: type ?? this.type,
      value: value ?? this.value,
      minSpend: minSpend ?? this.minSpend,
      maxDiscount: maxDiscount ?? this.maxDiscount,
    );
  }
}
