import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_empty_view.dart';

import '../../../../helpers/page_host.dart';

void main() {
  testWidgets('顯示空車文案與去逛逛按鈕', (tester) async {
    await tester.pumpWidget(hostWidget(CartEmptyView(onBrowse: () {})));

    expect(find.text('購物車是空的'), findsOneWidget);
    expect(find.text('去逛逛'), findsOneWidget);
  });

  testWidgets('按去逛逛時回報', (tester) async {
    var count = 0;

    await tester.pumpWidget(hostWidget(CartEmptyView(onBrowse: () => count++)));
    await tester.tap(find.text('去逛逛'));

    expect(count, 1);
  });
}
