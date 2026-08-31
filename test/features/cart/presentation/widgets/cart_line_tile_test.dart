import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_line_tile.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/page_host.dart';

void main() {
  late Map<String, int> calls;

  setUp(() => calls = {});

  Future<void> pumpTile(WidgetTester tester, CartItem item) {
    return tester.pumpWidget(
      hostWidget(
        CartLineTile(
          item: item,
          onToggleSelected: () => calls['toggle'] = (calls['toggle'] ?? 0) + 1,
          onIncrease: () => calls['increase'] = (calls['increase'] ?? 0) + 1,
          onDecrease: () => calls['decrease'] = (calls['decrease'] ?? 0) + 1,
          onRequestRemove: () => calls['remove'] = (calls['remove'] ?? 0) + 1,
          onLimitReached: () => calls['limit'] = (calls['limit'] ?? 0) + 1,
        ),
      ),
    );
  }

  testWidgets('顯示標題、單價與該列小計', (tester) async {
    await pumpTile(
      tester,
      cartItem(title: '洗面乳', unitPrice: 8.94, quantity: 3),
    );

    expect(find.text('洗面乳'), findsOneWidget);
    expect(find.text('NT\$8.94'), findsOneWidget);
    expect(find.text('NT\$26.82'), findsOneWidget);
  });

  testWidgets('有折扣時顯示原價', (tester) async {
    await pumpTile(tester, cartItem(unitPrice: 8.94, originalPrice: 9.99));

    expect(find.text('NT\$9.99'), findsOneWidget);
  });

  testWidgets('沒有折扣時不顯示原價', (tester) async {
    await pumpTile(tester, cartItem(unitPrice: 9.99, originalPrice: 9.99));

    // 單價與列小計都是 NT$9.99（數量 1），所以恰好兩個；沒有第三個原價。
    expect(find.text('NT\$9.99'), findsNWidgets(2));
  });

  testWidgets('勾選框反映勾選狀態', (tester) async {
    await pumpTile(tester, cartItem(selected: false));

    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));

    expect(checkbox.value, isFalse);
  });

  testWidgets('點勾選框回報切換', (tester) async {
    await pumpTile(tester, cartItem(selected: true));

    await tester.tap(find.byType(Checkbox));

    expect(calls['toggle'], 1);
  });

  testWidgets('點垃圾桶回報請求移除', (tester) async {
    await pumpTile(tester, cartItem());

    await tester.tap(find.byIcon(Icons.delete_outline));

    expect(calls['remove'], 1);
  });
}
