import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_theme.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/pages/cart_page.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_empty_view.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_line_tile.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

import '../../../../helpers/cart_fixtures.dart';

/// 掛購物車頁，並把 [items] 先放進購物車。
///
/// `cartProvider` 不是 autoDispose，也沒有外部依賴，所以不需要 override ——
/// 直接透過 notifier 塞初始資料最貼近真實流程。
Future<ProviderContainer> pumpCartPage(
  WidgetTester tester, {
  List<CartItem> items = const [],
}) async {
  final container = ProviderContainer(retry: (_, _) => null);
  addTearDown(container.dispose);

  for (final item in items) {
    container.read(cartProvider.notifier).add(item);
  }

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        builder: AppTheme.lockTextScale,
        home: const CartPage(),
      ),
    ),
  );
  await tester.pump();

  return container;
}

void main() {
  group('空車', () {
    testWidgets('顯示空車畫面', (tester) async {
      await pumpCartPage(tester);

      expect(find.byType(CartEmptyView), findsOneWidget);
    });

    testWidgets('不顯示清空按鈕', (tester) async {
      await pumpCartPage(tester);

      expect(find.text('清空'), findsNothing);
    });

    testWidgets('不顯示結帳列', (tester) async {
      await pumpCartPage(tester);

      expect(find.textContaining('去結帳'), findsNothing);
    });
  });

  group('有商品', () {
    testWidgets('每個商品一列', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1),
        cartItem(productId: 2),
      ]);

      expect(find.byType(CartLineTile), findsNWidgets(2));
    });

    testWidgets('顯示總計與去結帳', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1000, quantity: 1),
      ]);

      expect(find.text('去結帳(1)'), findsOneWidget);
    });

    testWidgets('取消勾選後總計跟著變', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1000, quantity: 1),
      ]);

      // 第一個 Checkbox 是商品列的（結帳列的全選在它後面）。
      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();

      expect(find.text('去結帳(0)'), findsOneWidget);
    });

    testWidgets('增加數量後件數變多', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1, stockLimit: 10),
      ]);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(find.text('去結帳(2)'), findsOneWidget);
    });
  });

  group('移除確認', () {
    testWidgets('按垃圾桶會先問，取消則不移除', (tester) async {
      await pumpCartPage(tester, items: [cartItem(productId: 1)]);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();

      expect(find.text('要移除這件商品嗎？'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(find.byType(CartLineTile), findsOneWidget);
    });

    testWidgets('確認後商品消失', (tester) async {
      await pumpCartPage(tester, items: [cartItem(productId: 1)]);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('移除'));
      await tester.pumpAndSettle();

      expect(find.byType(CartEmptyView), findsOneWidget);
    });
  });

  group('清空確認', () {
    testWidgets('確認後購物車變空', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1),
        cartItem(productId: 2),
      ]);

      await tester.tap(find.text('清空'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('確定清空'));
      await tester.pumpAndSettle();

      expect(find.byType(CartEmptyView), findsOneWidget);
    });
  });

  group('優惠券', () {
    testWidgets('輸入不存在的券碼顯示錯誤', (tester) async {
      await pumpCartPage(tester, items: [cartItem(productId: 1)]);

      await tester.enterText(find.byType(TextField), 'NOPE');
      await tester.tap(find.text('套用'));
      await tester.pumpAndSettle();

      expect(find.text('無此優惠券代碼'), findsOneWidget);
    });

    testWidgets('輸入有效券碼後顯示已套用', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1200, quantity: 1),
      ]);

      await tester.enterText(find.byType(TextField), 'SAVE100');
      await tester.tap(find.text('套用'));
      await tester.pumpAndSettle();

      expect(find.text('已套用 SAVE100'), findsOneWidget);
      expect(find.text('-NT\$100.00'), findsOneWidget);
    });

    testWidgets('券碼空白時提示先輸入', (tester) async {
      await pumpCartPage(tester, items: [cartItem(productId: 1)]);

      await tester.tap(find.text('套用'));
      await tester.pumpAndSettle();

      expect(find.text('請輸入優惠券代碼'), findsOneWidget);
    });
  });
}
