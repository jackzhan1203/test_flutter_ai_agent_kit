import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_state.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 購物車狀態的唯一入口。
///
/// 放在 `shared/` 而不是 `features/cart/`：商品列表頁要顯示徽章件數、
/// 商品詳情頁要加入購物車，兩處都在 product feature，而專案禁止 feature 互相
/// import。依專案規則「一旦有第二個 feature 需要就提升到 shared/」。
///
/// 所有方法都只改狀態、不碰 UI ——「要不要彈確認對話框」「失敗要顯示什麼訊息」
/// 一律由頁面決定。
class CartNotifier extends Notifier<CartState> {
  @override
  CartState build() => const CartState();

  /// 加入商品；同商品累加數量。
  ///
  /// 回傳 `false` 代表沒加成功（庫存為 0，或已達數量上限），
  /// 由呼叫端決定要顯示什麼提示。
  bool add(CartItem item) {
    // 售完商品在詳情頁本來就按不下加入購物車（`ProductDetailActionBar.purchasable`），
    // 這一層防守是為了讓 provider 的單元測試能直接驗到這條邊界。
    if (item.stockLimit <= 0) return false;

    final index = state.items.indexWhere((e) => e.productId == item.productId);

    if (index < 0) {
      state = state.copyWith(items: [...state.items, item]);
      return true;
    }

    final existing = state.items[index];
    if (existing.quantity >= existing.maxQuantity) return false;

    final quantity =
        min(existing.quantity + item.quantity, existing.maxQuantity);

    state = state.copyWith(
      items: _withItemAt(index, existing.copyWith(quantity: quantity)),
    );
    return true;
  }

  /// 直接設定數量，夾在 `1..maxQuantity` 之間。
  void setQuantity(int productId, int quantity) {
    _updateItem(
      productId,
      (item) => item.copyWith(
        quantity: quantity.clamp(1, item.maxQuantity).toInt(),
      ),
    );
  }

  void increase(int productId) {
    _updateItem(
      productId,
      (item) => item.quantity >= item.maxQuantity
          ? item
          : item.copyWith(quantity: item.quantity + 1),
    );
  }

  /// 數量減一。**數量為 1 時不動作** ——
  /// 「減到 0 就移除」這個決定屬於 UI（要先彈確認對話框），
  /// 由頁面在該情況下改呼叫 [remove]。
  void decrease(int productId) {
    _updateItem(
      productId,
      (item) => item.quantity <= 1
          ? item
          : item.copyWith(quantity: item.quantity - 1),
    );
  }

  void remove(int productId) {
    state = state.copyWith(
      items: state.items.where((e) => e.productId != productId).toList(),
    );
  }

  /// 清空購物車，連券一起清掉。
  void clear() {
    state = const CartState();
  }

  /// 移除已勾選的項目並清掉券。確認下單後呼叫。
  ///
  /// **未勾選的商品留在車上** —— 使用者沒結帳的東西不該消失。
  void removeSelected() {
    state = CartState(items: state.items.where((e) => !e.selected).toList());
  }

  void toggleSelected(int productId) {
    _updateItem(productId, (item) => item.copyWith(selected: !item.selected));
  }

  void setAllSelected(bool value) {
    state = state.copyWith(
      items: [for (final e in state.items) e.copyWith(selected: value)],
    );
  }

  /// 套用優惠券。**不驗證門檻** —— 門檻由 `CartSummary` 判斷，
  /// 未達門檻時折抵算 0 並在畫面標示原因，券本身保留。
  void applyCoupon(Coupon coupon) {
    state = state.copyWith(appliedCoupon: coupon);
  }

  void removeCoupon() {
    state = state.copyWith(clearCoupon: true);
  }

  /// 套用 [transform] 到指定商品；找不到就什麼都不做。
  void _updateItem(int productId, CartItem Function(CartItem) transform) {
    final index = state.items.indexWhere((e) => e.productId == productId);
    if (index < 0) return;

    state = state.copyWith(
      items: _withItemAt(index, transform(state.items[index])),
    );
  }

  /// 換掉第 [index] 個項目，回傳全新的清單（欄位是 `final`，不就地修改）。
  List<CartItem> _withItemAt(int index, CartItem item) => [
        for (var i = 0; i < state.items.length; i++)
          if (i == index) item else state.items[i],
      ];
}

/// **刻意不加 `autoDispose`。** 專案其他 provider 都是 autoDispose，
/// 但購物車必須跨頁存活 —— 離開購物車頁回商品列表，車上的東西不能消失。
final cartProvider =
    NotifierProvider<CartNotifier, CartState>(CartNotifier.new);

/// 購物車的金額明細。運費政策用 `CartSummary.from` 的預設值（`standard`）。
final cartSummaryProvider = Provider<CartSummary>((ref) {
  final cart = ref.watch(cartProvider);
  return CartSummary.from(items: cart.items, coupon: cart.appliedCoupon);
});

/// AppBar 徽章用的件數：**所有**項目的數量加總，不看勾選 ——
/// 徽章代表「車上有幾件」，與結帳勾選無關。
final cartItemCountProvider = Provider<int>((ref) {
  final items = ref.watch(cartProvider).items;
  return items.fold<int>(0, (sum, e) => sum + e.quantity);
});
