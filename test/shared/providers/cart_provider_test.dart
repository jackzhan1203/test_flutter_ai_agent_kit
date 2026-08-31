import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_state.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

import '../../helpers/cart_fixtures.dart';
import '../../helpers/provider_container.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = createContainer();
  });

  CartState cart() => container.read(cartProvider);
  CartNotifier notifier() => container.read(cartProvider.notifier);

  group('初始狀態', () {
    test('是空車且沒有套用券', () {
      expect(cart().items, isEmpty);
      expect(cart().appliedCoupon, isNull);
    });
  });

  group('add', () {
    test('加入新商品', () {
      expect(notifier().add(cartItem(productId: 1)), isTrue);

      expect(cart().items, hasLength(1));
      expect(cart().items.first.quantity, 1);
    });

    test('同商品再加入時累加數量，不新增一列', () {
      notifier().add(cartItem(productId: 1));
      notifier().add(cartItem(productId: 1));

      expect(cart().items, hasLength(1));
      expect(cart().items.first.quantity, 2);
    });

    test('不同商品各自一列', () {
      notifier().add(cartItem(productId: 1));
      notifier().add(cartItem(productId: 2));

      expect(cart().items, hasLength(2));
    });

    test('已達數量上限時回 false 且狀態不變', () {
      notifier().add(cartItem(productId: 1, stockLimit: 1));

      expect(notifier().add(cartItem(productId: 1, stockLimit: 1)), isFalse);
      expect(cart().items.first.quantity, 1);
    });

    test('庫存為 0 的商品拒絕加入', () {
      expect(notifier().add(cartItem(productId: 1, stockLimit: 0)), isFalse);
      expect(cart().items, isEmpty);
    });
  });

  group('數量控制', () {
    setUp(() => notifier().add(cartItem(productId: 1, stockLimit: 3)));

    test('increase 加一', () {
      notifier().increase(1);

      expect(cart().items.first.quantity, 2);
    });

    test('increase 到上限後不再增加', () {
      notifier().setQuantity(1, 3);
      notifier().increase(1);

      expect(cart().items.first.quantity, 3);
    });

    test('decrease 減一', () {
      notifier().setQuantity(1, 2);
      notifier().decrease(1);

      expect(cart().items.first.quantity, 1);
    });

    test('decrease 在數量為 1 時不動作，也不移除', () {
      notifier().decrease(1);

      expect(cart().items.first.quantity, 1);
      expect(cart().items, hasLength(1));
    });

    test('setQuantity 超過上限時夾到上限', () {
      notifier().setQuantity(1, 999);

      expect(cart().items.first.quantity, 3);
    });

    test('setQuantity 小於 1 時夾到 1', () {
      notifier().setQuantity(1, 0);

      expect(cart().items.first.quantity, 1);
    });

    test('對不存在的商品操作不拋例外', () {
      notifier().setQuantity(999, 5);
      notifier().increase(999);
      notifier().decrease(999);

      expect(cart().items, hasLength(1));
    });
  });

  group('移除與清空', () {
    setUp(() {
      notifier().add(cartItem(productId: 1));
      notifier().add(cartItem(productId: 2, selected: false));
      notifier().applyCoupon(fixedCoupon);
    });

    test('remove 只移除指定商品', () {
      notifier().remove(1);

      expect(cart().items, hasLength(1));
      expect(cart().items.first.productId, 2);
    });

    test('clear 清掉商品與券', () {
      notifier().clear();

      expect(cart().items, isEmpty);
      expect(cart().appliedCoupon, isNull);
    });

    test('removeSelected 只移除勾選項目並清掉券', () {
      notifier().removeSelected();

      expect(cart().items, hasLength(1));
      expect(cart().items.first.productId, 2);
      expect(cart().appliedCoupon, isNull);
    });
  });

  group('勾選', () {
    setUp(() {
      notifier().add(cartItem(productId: 1));
      notifier().add(cartItem(productId: 2));
    });

    test('toggleSelected 只切換指定商品', () {
      notifier().toggleSelected(1);

      expect(cart().items[0].selected, isFalse);
      expect(cart().items[1].selected, isTrue);
    });

    test('setAllSelected 一次改全部', () {
      notifier().setAllSelected(false);

      expect(cart().items.every((e) => e.selected), isFalse);
    });
  });

  group('優惠券', () {
    test('applyCoupon 存入券', () {
      notifier().applyCoupon(fixedCoupon);

      expect(cart().appliedCoupon?.code, 'SAVE100');
    });

    test('applyCoupon 不驗證門檻，未達門檻的券照樣存進去', () {
      notifier().add(cartItem(productId: 1, unitPrice: 10));
      notifier().applyCoupon(fixedCoupon);

      expect(cart().appliedCoupon, isNotNull);
    });

    test('removeCoupon 清掉券但保留商品', () {
      notifier().add(cartItem(productId: 1));
      notifier().applyCoupon(fixedCoupon);
      notifier().removeCoupon();

      expect(cart().appliedCoupon, isNull);
      expect(cart().items, hasLength(1));
    });
  });

  group('cartItemCountProvider', () {
    test('是所有項目的數量加總', () {
      notifier().add(cartItem(productId: 1, quantity: 2));
      notifier().add(cartItem(productId: 2, quantity: 3));

      expect(container.read(cartItemCountProvider), 5);
    });

    test('不受勾選影響 —— 徽章代表車上有幾件', () {
      notifier().add(cartItem(productId: 1, quantity: 2));
      notifier().setAllSelected(false);

      expect(container.read(cartItemCountProvider), 2);
    });

    test('空車時是 0', () {
      expect(container.read(cartItemCountProvider), 0);
    });
  });

  group('cartSummaryProvider', () {
    test('跟著購物車變化重算', () {
      notifier().add(cartItem(productId: 1, unitPrice: 100, quantity: 2));

      expect(container.read(cartSummaryProvider).subtotal, 200);

      notifier().increase(1);

      expect(container.read(cartSummaryProvider).subtotal, 300);
    });

    test('套用券後總計反映折抵', () {
      notifier().add(cartItem(productId: 1, unitPrice: 1200, quantity: 1));
      notifier().applyCoupon(fixedCoupon);

      // 1,200 − 100 折抵 + 60 運費 − 60 免運 = 1,100
      expect(container.read(cartSummaryProvider).total, 1100);
    });
  });
}
