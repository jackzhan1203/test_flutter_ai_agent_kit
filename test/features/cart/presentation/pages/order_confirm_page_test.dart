import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_theme.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/pages/order_confirm_page.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

import '../../../../helpers/cart_fixtures.dart';

/// 掛訂單確認頁。
///
/// 頁面內會 `context.go`，所以必須掛在真的 `GoRouter` 底下 ——
/// 這裡用一個只有兩條路徑的極簡 router，不牽動正式路由設定。
Future<ProviderContainer> pumpConfirmPage(
  WidgetTester tester, {
  List<CartItem> items = const [],
}) async {
  final container = ProviderContainer(retry: (_, _) => null);
  addTearDown(container.dispose);

  for (final item in items) {
    container.read(cartProvider.notifier).add(item);
  }

  final router = GoRouter(
    initialLocation: '/confirm',
    routes: [
      GoRoute(path: '/confirm', builder: (_, _) => const OrderConfirmPage()),
      GoRoute(
        path: '/products',
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('商品列表'))),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        builder: AppTheme.lockTextScale,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();

  return container;
}

void main() {
  group('沒有可結帳的項目', () {
    testWidgets('顯示空狀態而不是空白畫面', (tester) async {
      await pumpConfirmPage(tester);

      expect(find.text('沒有可結帳的商品'), findsOneWidget);
    });

    testWidgets('全部未勾選時也是空狀態', (tester) async {
      await pumpConfirmPage(tester, items: [cartItem(selected: false)]);

      expect(find.text('沒有可結帳的商品'), findsOneWidget);
    });

    testWidgets('不顯示確認下單按鈕', (tester) async {
      await pumpConfirmPage(tester);

      expect(find.text('確認下單'), findsNothing);
    });
  });

  group('有可結帳的項目', () {
    testWidgets('只列出勾選的商品', (tester) async {
      await pumpConfirmPage(tester, items: [
        cartItem(productId: 1, title: '要買的'),
        cartItem(productId: 2, title: '不買的', selected: false),
      ]);

      expect(find.text('要買的'), findsOneWidget);
      expect(find.text('不買的'), findsNothing);
    });

    testWidgets('顯示金額明細與總計', (tester) async {
      await pumpConfirmPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1000, quantity: 1),
      ]);

      expect(find.text('確認下單'), findsOneWidget);
      // 1,000 達免運門檻，總計就是 1,000。同一個金額在四處出現：
      // 商品列的該列小計、明細的小計、明細的總計、底部確認列的總計。
      expect(find.text('NT\$1,000.00'), findsNWidgets(4));
    });

    testWidgets('下單後只移除勾選項目，未勾選的留在車上', (tester) async {
      final container = await pumpConfirmPage(tester, items: [
        cartItem(productId: 1),
        cartItem(productId: 2, selected: false),
      ]);

      await tester.tap(find.text('確認下單'));
      await tester.pumpAndSettle();

      final items = container.read(cartProvider).items;

      expect(items, hasLength(1));
      expect(items.first.productId, 2);
    });

    testWidgets('下單後清掉已套用的券', (tester) async {
      final container = await pumpConfirmPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1200, quantity: 1),
      ]);
      container.read(cartProvider.notifier).applyCoupon(fixedCoupon);
      await tester.pump();

      await tester.tap(find.text('確認下單'));
      await tester.pumpAndSettle();

      expect(container.read(cartProvider).appliedCoupon, isNull);
    });

    testWidgets('下單後回到商品列表並提示成功', (tester) async {
      await pumpConfirmPage(tester, items: [cartItem(productId: 1)]);

      await tester.tap(find.text('確認下單'));
      await tester.pump();

      expect(find.text('訂單已送出'), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.text('商品列表'), findsOneWidget);
    });
  });
}
