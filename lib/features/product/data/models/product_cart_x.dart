import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/money.dart';

/// `Product` → `CartItem` 的轉換。
///
/// 刻意放在 **product 這一側**：依賴方向是 product → shared，符合專案規則。
/// 若反過來寫成 `CartItem.fromProduct(product)`，`shared/` 就會反向依賴
/// product feature —— 那是明文禁止的。
extension ProductCartX on Product {
  /// 以目前的商品資料建立購物車項目：數量 1、預設勾選。
  ///
  /// 金額在此處就 round 到分，之後購物車的所有運算都建立在可顯示的精確值上。
  CartItem toCartItem() {
    return CartItem(
      productId: id,
      title: title,
      thumbnail: thumbnail,
      unitPrice: roundToCents(discountedPrice),
      originalPrice: roundToCents(price),
      stockLimit: stock,
      quantity: 1,
      selected: true,
    );
  }
}
