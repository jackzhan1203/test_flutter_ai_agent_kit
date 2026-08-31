import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_checkout_bar.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/page_host.dart';

void main() {
  late List<bool> selectAllCalls;
  late int checkoutCount;

  setUp(() {
    selectAllCalls = [];
    checkoutCount = 0;
  });

  Future<void> pumpBar(
    WidgetTester tester, {
    required List<CartItem> items,
    bool allSelected = true,
    bool checkoutEnabled = true,
  }) {
    final summary = CartSummary.from(items: items, coupon: null);

    return tester.pumpWidget(
      hostWidget(
        CartCheckoutBar(
          allSelected: allSelected,
          summary: summary,
          onSelectAllChanged: selectAllCalls.add,
          onCheckout: checkoutEnabled ? () => checkoutCount++ : null,
        ),
      ),
    );
  }

  testWidgets('顯示總計與勾選件數', (tester) async {
    await pumpBar(tester, items: [cartItem(unitPrice: 1000, quantity: 1)]);

    // 1,000 達免運門檻 → 總計就是 1,000。
    expect(find.text('NT\$1,000.00'), findsOneWidget);
    expect(find.text('去結帳(1)'), findsOneWidget);
  });

  testWidgets('全選勾選框反映狀態', (tester) async {
    await pumpBar(
      tester,
      items: [cartItem()],
      allSelected: false,
    );

    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
  });

  testWidgets('切換全選時回報新值', (tester) async {
    await pumpBar(tester, items: [cartItem()], allSelected: false);

    await tester.tap(find.byType(Checkbox));

    expect(selectAllCalls, [true]);
  });

  testWidgets('可結帳時按下去會觸發', (tester) async {
    await pumpBar(tester, items: [cartItem()]);

    await tester.tap(find.text('去結帳(1)'));

    expect(checkoutCount, 1);
  });

  testWidgets('停用時按下去不會觸發', (tester) async {
    await pumpBar(
      tester,
      items: [cartItem(selected: false)],
      checkoutEnabled: false,
    );

    await tester.tap(find.text('去結帳(0)'));

    expect(checkoutCount, 0);
  });
}
