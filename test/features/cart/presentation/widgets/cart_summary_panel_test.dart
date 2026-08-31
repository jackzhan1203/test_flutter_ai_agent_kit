import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_summary_panel.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/page_host.dart';

void main() {
  Future<void> pumpPanel(
    WidgetTester tester, {
    required CartSummary summary,
    Coupon? coupon,
  }) {
    return tester.pumpWidget(
      hostWidget(CartSummaryPanel(summary: summary, coupon: coupon)),
    );
  }

  testWidgets('顯示小計與勾選件數', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 100, quantity: 3)],
        coupon: null,
      ),
    );

    expect(find.text('小計（勾選 3 件）'), findsOneWidget);
    expect(find.text('NT\$300.00'), findsOneWidget);
  });

  testWidgets('未達免運門檻時不顯示運費折抵列', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 100, quantity: 1)],
        coupon: null,
      ),
    );

    expect(find.text('運費'), findsOneWidget);
    expect(find.text('運費折抵'), findsNothing);
  });

  testWidgets('滿額免運時顯示運費折抵列', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 1000, quantity: 1)],
        coupon: null,
      ),
    );

    expect(find.text('運費折抵'), findsOneWidget);
    expect(find.text('-NT\$60.00'), findsOneWidget);
  });

  testWidgets('沒有套用券時不顯示券列', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 100, quantity: 1)],
        coupon: null,
      ),
    );

    expect(find.textContaining('優惠券'), findsNothing);
  });

  testWidgets('券生效時顯示券碼與折抵金額', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 1200, quantity: 1)],
        coupon: fixedCoupon,
      ),
      coupon: fixedCoupon,
    );

    expect(find.text('優惠券 SAVE100'), findsOneWidget);
    expect(find.text('-NT\$100.00'), findsOneWidget);
  });

  testWidgets('未達券門檻時顯示還差多少', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 940, quantity: 1)],
        coupon: fixedCoupon,
      ),
      coupon: fixedCoupon,
    );

    expect(
      find.text('未達 NT\$1,000.00 門檻，還需 NT\$60.00'),
      findsOneWidget,
    );
  });

  testWidgets('沒有勾選任何商品時提示先勾選', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 940, quantity: 1, selected: false)],
        coupon: fixedCoupon,
      ),
      coupon: fixedCoupon,
    );

    expect(find.text('請先勾選要結帳的商品'), findsOneWidget);
  });
}
