import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/quantity_stepper.dart';

import '../../../../helpers/page_host.dart';

void main() {
  /// 記錄每個 callback 被呼叫的次數。
  late Map<String, int> calls;

  setUp(() => calls = {});

  Future<void> pumpStepper(
    WidgetTester tester, {
    required int quantity,
    int maxQuantity = 10,
  }) {
    return tester.pumpWidget(
      hostWidget(
        QuantityStepper(
          quantity: quantity,
          maxQuantity: maxQuantity,
          onIncrease: () => calls['increase'] = (calls['increase'] ?? 0) + 1,
          onDecrease: () => calls['decrease'] = (calls['decrease'] ?? 0) + 1,
          onRequestRemove: () => calls['remove'] = (calls['remove'] ?? 0) + 1,
          onLimitReached: () => calls['limit'] = (calls['limit'] ?? 0) + 1,
        ),
      ),
    );
  }

  testWidgets('顯示目前數量', (tester) async {
    await pumpStepper(tester, quantity: 3);

    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('未達上限時按 ＋ 觸發 onIncrease', (tester) async {
    await pumpStepper(tester, quantity: 3, maxQuantity: 10);

    await tester.tap(find.byIcon(Icons.add));

    expect(calls['increase'], 1);
    expect(calls['limit'], isNull);
  });

  testWidgets('已達上限時按 ＋ 改為觸發 onLimitReached', (tester) async {
    await pumpStepper(tester, quantity: 10, maxQuantity: 10);

    await tester.tap(find.byIcon(Icons.add));

    expect(calls['limit'], 1);
    expect(calls['increase'], isNull);
  });

  testWidgets('數量大於 1 時按 − 觸發 onDecrease', (tester) async {
    await pumpStepper(tester, quantity: 2);

    await tester.tap(find.byIcon(Icons.remove));

    expect(calls['decrease'], 1);
    expect(calls['remove'], isNull);
  });

  testWidgets('數量為 1 時按 − 改為請求移除，不會把數量變成 0', (tester) async {
    await pumpStepper(tester, quantity: 1);

    await tester.tap(find.byIcon(Icons.remove));

    expect(calls['remove'], 1);
    expect(calls['decrease'], isNull);
  });
}
