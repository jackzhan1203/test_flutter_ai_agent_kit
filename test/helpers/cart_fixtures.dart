import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 購物車的一列假資料。
///
/// 預設值刻意選 `unitPrice: 8.94` / `originalPrice: 9.99` —— 與
/// `product_fixtures.dart` 的 `price: 9.99, discountPercentage: 10.48` 換算後一致，
/// 兩份假資料因此可以互相對照。
CartItem cartItem({
  int productId = 1,
  String title = '測試商品',
  double unitPrice = 8.94,
  double originalPrice = 9.99,
  int stockLimit = 99,
  int quantity = 1,
  bool selected = true,
}) {
  return CartItem(
    productId: productId,
    title: title,
    thumbnail: 'https://example.com/thumbnail.webp',
    unitPrice: unitPrice,
    originalPrice: originalPrice,
    stockLimit: stockLimit,
    quantity: quantity,
    selected: selected,
  );
}

/// 固定金額券：滿 NT$1,000 折 NT$100。
const Coupon fixedCoupon = Coupon(
  code: 'SAVE100',
  label: '滿 NT\$1,000 折 NT\$100',
  type: CouponType.fixedAmount,
  value: 100,
  minSpend: 1000,
);

/// 百分比券：滿 NT$500 打 85 折，最高折 NT$300。
const Coupon percentCoupon = Coupon(
  code: 'PCT15',
  label: '滿 NT\$500 打 85 折（最高折 NT\$300）',
  type: CouponType.percentage,
  value: 15,
  minSpend: 500,
  maxDiscount: 300,
);
