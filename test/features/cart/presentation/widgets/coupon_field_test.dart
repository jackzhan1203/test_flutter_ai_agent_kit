import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/coupon_field.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/page_host.dart';

void main() {
  late List<String> applied;
  late int removeCount;

  setUp(() {
    applied = [];
    removeCount = 0;
  });

  Future<void> pumpField(
    WidgetTester tester, {
    Coupon? coupon,
    String? errorMessage,
  }) {
    return tester.pumpWidget(
      hostWidget(
        CouponField(
          applied: coupon,
          errorMessage: errorMessage,
          onApply: applied.add,
          onRemove: () => removeCount++,
        ),
      ),
    );
  }

  group('尚未套用券', () {
    testWidgets('顯示輸入框與套用鈕', (tester) async {
      await pumpField(tester);

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('套用'), findsOneWidget);
    });

    testWidgets('按套用時回報輸入的券碼', (tester) async {
      await pumpField(tester);

      await tester.enterText(find.byType(TextField), 'SAVE100');
      await tester.tap(find.text('套用'));

      expect(applied, ['SAVE100']);
    });

    testWidgets('有錯誤訊息時顯示出來', (tester) async {
      await pumpField(tester, errorMessage: '無此優惠券代碼');

      expect(find.text('無此優惠券代碼'), findsOneWidget);
    });

    testWidgets('沒有錯誤時不顯示錯誤區塊', (tester) async {
      await pumpField(tester);

      expect(find.textContaining('無此'), findsNothing);
    });
  });

  group('已套用券', () {
    testWidgets('顯示券的說明與移除鈕，不再顯示輸入框', (tester) async {
      await pumpField(tester, coupon: fixedCoupon);

      expect(find.textContaining('SAVE100'), findsOneWidget);
      expect(find.text('滿 NT\$1,000 折 NT\$100'), findsOneWidget);
      expect(find.text('移除'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('按移除時回報', (tester) async {
      await pumpField(tester, coupon: fixedCoupon);

      await tester.tap(find.text('移除'));

      expect(removeCount, 1);
    });
  });
}
