import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_line_tile.dart';

import '../../../../helpers/page_host.dart';
import '../../../../helpers/product_fixtures.dart';

void main() {
  testWidgets('初始沒有徽章', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient()));
    await tester.pumpAndSettle();

    // Badge 一直存在，但 0 件時標籤不可見。
    final badge = tester.widget<Badge>(find.byType(Badge));

    expect(badge.isLabelVisible, isFalse);
  });

  testWidgets('點購物車圖示進到購物車頁', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.shopping_cart_outlined));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, '購物車'), findsOneWidget);
    expect(find.text('購物車是空的'), findsOneWidget);
  });

  testWidgets('從詳情頁加入購物車後徽章顯示件數', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient(product: productJson(id: 1))));
    await tester.pumpAndSettle();

    // 進詳情頁。
    await tester.tap(find.text('測試商品').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('加入購物車'));
    await tester.pumpAndSettle();

    expect(find.text('已加入購物車'), findsOneWidget);

    // 回列表看徽章。詳情頁的返回鈕是自訂的沉浸式圓鈕，不是 Material BackButton，
    // 所以 tester.pageBack() 找不到它，直接點圖示。
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    final badge = tester.widget<Badge>(find.byType(Badge));

    expect(badge.isLabelVisible, isTrue);
    expect(badge.label, isNotNull);
  });

  testWidgets('加入購物車後購物車頁看得到那件商品', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient(product: productJson(id: 1))));
    await tester.pumpAndSettle();

    await tester.tap(find.text('測試商品').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('加入購物車'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.shopping_cart_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(CartLineTile), findsOneWidget);
  });

  testWidgets('立即購買直接進購物車頁', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient(product: productJson(id: 1))));
    await tester.pumpAndSettle();

    await tester.tap(find.text('測試商品').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('立即購買'));
    await tester.pumpAndSettle();

    expect(find.byType(CartLineTile), findsOneWidget);
  });
}
