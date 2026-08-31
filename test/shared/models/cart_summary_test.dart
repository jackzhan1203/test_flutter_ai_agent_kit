import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/shipping_policy.dart';

import '../../helpers/cart_fixtures.dart';

/// 便利包裝：預設用 standard 政策（運費 60、滿 1,000 免運）。
CartSummary summaryOf(List<CartItem> items, {Coupon? coupon, ShippingPolicy? policy}) {
  return CartSummary.from(
    items: items,
    coupon: coupon,
    policy: policy ?? ShippingPolicy.standard,
  );
}

void main() {
  group('小計只算勾選項目', () {
    test('全部勾選時是各列相加', () {
      final summary = summaryOf([
        cartItem(productId: 1, unitPrice: 100, quantity: 2),
        cartItem(productId: 2, unitPrice: 50, quantity: 1),
      ]);

      expect(summary.subtotal, 250);
      expect(summary.selectedQuantity, 3);
    });

    test('未勾選的項目不計入', () {
      final summary = summaryOf([
        cartItem(productId: 1, unitPrice: 100, quantity: 2),
        cartItem(productId: 2, unitPrice: 50, quantity: 1, selected: false),
      ]);

      expect(summary.subtotal, 200);
      expect(summary.selectedQuantity, 2);
    });

    test('各列相加等於小計，不差一分錢', () {
      final summary = summaryOf([
        cartItem(productId: 1, unitPrice: 8.94, quantity: 3),
        cartItem(productId: 2, unitPrice: 8.94, quantity: 7),
      ]);

      expect(summary.subtotal, 26.82 + 62.58);
      expect(summary.subtotal, 89.40);
    });
  });

  group('空車與全部取消勾選', () {
    test('空車時全部為 0', () {
      final summary = summaryOf([]);

      expect(summary.subtotal, 0);
      expect(summary.shippingFee, 0);
      expect(summary.total, 0);
      expect(summary.selectedQuantity, 0);
    });

    test('有商品但全部取消勾選時不收運費', () {
      final summary = summaryOf([
        cartItem(unitPrice: 100, quantity: 1, selected: false),
      ]);

      expect(summary.subtotal, 0);
      expect(summary.shippingFee, 0);
      expect(summary.total, 0);
    });

    test('全部取消勾選時已套用的券回報 noSelectedItems', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 100, quantity: 1, selected: false)],
        coupon: fixedCoupon,
      );

      expect(summary.couponDiscount, 0);
      expect(summary.couponIssue, CouponIssue.noSelectedItems);
    });
  });

  group('運費與滿額免運', () {
    test('未達門檻時收運費', () {
      final summary = summaryOf([cartItem(unitPrice: 999, quantity: 1)]);

      expect(summary.shippingFee, 60);
      expect(summary.shippingDiscount, 0);
      expect(summary.total, 1059);
    });

    test('小計恰好等於門檻時免運', () {
      final summary = summaryOf([cartItem(unitPrice: 1000, quantity: 1)]);

      expect(summary.shippingFee, 60);
      expect(summary.shippingDiscount, 60);
      expect(summary.total, 1000);
    });

    test('超過門檻時免運', () {
      final summary = summaryOf([cartItem(unitPrice: 1500, quantity: 1)]);

      expect(summary.shippingDiscount, 60);
      expect(summary.total, 1500);
    });

    test('可注入不同政策', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 300, quantity: 1)],
        policy: const ShippingPolicy(fee: 100, freeThreshold: 200),
      );

      expect(summary.shippingFee, 100);
      expect(summary.shippingDiscount, 100);
    });
  });

  group('免運門檻看的是券折抵前的小計', () {
    test('套券後金額掉到門檻以下仍然免運', () {
      // 小計 1,040 → 免運；券折 100 之後是 940，但運費不受影響。
      final summary = summaryOf(
        [cartItem(unitPrice: 1040, quantity: 1)],
        coupon: fixedCoupon,
      );

      expect(summary.subtotal, 1040);
      expect(summary.couponDiscount, 100);
      expect(summary.shippingDiscount, 60);
      expect(summary.total, 940);
    });
  });

  group('固定金額券', () {
    test('達門檻時折抵指定金額', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 1200, quantity: 1)],
        coupon: fixedCoupon,
      );

      expect(summary.couponDiscount, 100);
      expect(summary.couponIssue, isNull);
      expect(summary.total, 1100);
    });

    test('小計恰好等於門檻時券生效', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 1000, quantity: 1)],
        coupon: fixedCoupon,
      );

      expect(summary.couponDiscount, 100);
      expect(summary.couponIssue, isNull);
    });

    test('未達門檻時折抵 0 並回報原因，券不移除', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 940, quantity: 1)],
        coupon: fixedCoupon,
      );

      expect(summary.couponDiscount, 0);
      expect(summary.couponIssue, CouponIssue.belowMinSpend);
      expect(summary.total, 1000);
    });

    test('折抵金額不得超過小計', () {
      const bigCoupon = Coupon(
        code: 'BIG',
        label: '無門檻折 NT\$100',
        type: CouponType.fixedAmount,
        value: 100,
        minSpend: 0,
      );

      final summary = summaryOf(
        [cartItem(unitPrice: 50, quantity: 1)],
        coupon: bigCoupon,
      );

      expect(summary.couponDiscount, 50);
      // 商品免費了，但運費照收。
      expect(summary.total, 60);
    });
  });

  group('百分比券', () {
    test('依百分比折抵', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 1000, quantity: 1)],
        coupon: percentCoupon,
      );

      expect(summary.couponDiscount, 150);
    });

    test('折抵受 maxDiscount 上限限制', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 5000, quantity: 1)],
        coupon: percentCoupon,
      );

      // 5,000 × 15% = 750，但上限是 300。
      expect(summary.couponDiscount, 300);
    });

    test('maxDiscount 為 null 時不設上限', () {
      const noCap = Coupon(
        code: 'PCT10',
        label: '全站 9 折',
        type: CouponType.percentage,
        value: 10,
        minSpend: 0,
      );

      final summary = summaryOf(
        [cartItem(unitPrice: 5000, quantity: 1)],
        coupon: noCap,
      );

      expect(summary.couponDiscount, 500);
    });

    test('折抵金額 round 到分', () {
      const odd = Coupon(
        code: 'PCT3',
        label: '全站折 3%',
        type: CouponType.percentage,
        value: 3,
        minSpend: 0,
      );

      // 26.82 × 3% = 0.8046 → 0.80
      final summary = summaryOf(
        [cartItem(unitPrice: 8.94, quantity: 3)],
        coupon: odd,
      );

      expect(summary.couponDiscount, 0.80);
    });
  });

  group('沒有套用券', () {
    test('折抵 0 且沒有 issue', () {
      final summary = summaryOf([cartItem(unitPrice: 100, quantity: 1)]);

      expect(summary.couponDiscount, 0);
      expect(summary.couponIssue, isNull);
    });
  });
}
