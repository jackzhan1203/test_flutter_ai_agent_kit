import 'dart:math';

import 'package:test_flutter_ai_agent_kit/shared/models/money.dart';

/// 單一數量上限。庫存再多也不讓使用者一次買超過這個數。
const int _quantityCap = 99;

/// 購物車裡的一列商品。
///
/// 存的是**加入當下的商品快照**而不是 `Product`：購物車因此完全不依賴 product
/// feature（專案禁止 feature 互相 import），也不必為了六個欄位扛著整包 reviews 陣列。
///
/// 純記憶體購物車不重新向 API 校驗庫存與價格，所以快照就是唯一事實 ——
/// 這是規格明確排除的範圍，不是疏漏。
///
/// 刻意不寫 `fromJson` / `toJson`：購物車不做本地儲存，沒有序列化需求。
/// 也不寫 `==` / `hashCode` —— 專案只有 `ProductQuery` 需要值比較（它當 family key），
/// 這裡沒有那個需求，測試改為逐一斷言欄位。
class CartItem {
  final int productId;
  final String title;
  final String thumbnail;

  /// 加入當下的折扣後單價，已 round 到分。
  final double unitPrice;

  /// 加入當下的原價，已 round 到分。用來顯示刪除線。
  final double originalPrice;

  /// 加入當下的庫存。
  final int stockLimit;

  final int quantity;

  /// 是否勾選結帳。小計、優惠券、運費、總計全部只算勾選的項目。
  final bool selected;

  const CartItem({
    required this.productId,
    required this.title,
    required this.thumbnail,
    required this.unitPrice,
    required this.originalPrice,
    required this.stockLimit,
    required this.quantity,
    required this.selected,
  });

  /// 這一列的金額。
  ///
  /// 乘完要再 round 一次：`unitPrice` 雖已是分為單位，`8.94 * 7` 在 IEEE754 下
  /// 仍會得到 `62.580000000000005`。不 round 的話畫面會出現差一分錢，
  /// 測試也無法用精確值斷言。
  double get lineTotal => roundToCents(unitPrice * quantity);

  /// 數量上限：庫存與 [_quantityCap] 取小。
  int get maxQuantity => min(stockLimit, _quantityCap);

  /// 是否有折扣（決定要不要顯示加刪除線的原價）。
  bool get hasDiscount => originalPrice > unitPrice;

  CartItem copyWith({
    int? productId,
    String? title,
    String? thumbnail,
    double? unitPrice,
    double? originalPrice,
    int? stockLimit,
    int? quantity,
    bool? selected,
  }) {
    return CartItem(
      productId: productId ?? this.productId,
      title: title ?? this.title,
      thumbnail: thumbnail ?? this.thumbnail,
      unitPrice: unitPrice ?? this.unitPrice,
      originalPrice: originalPrice ?? this.originalPrice,
      stockLimit: stockLimit ?? this.stockLimit,
      quantity: quantity ?? this.quantity,
      selected: selected ?? this.selected,
    );
  }
}
