import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_detail_action_bar.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_grid_card.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_list_tile.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_search_bar.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_skeleton.dart';

import '../../../../helpers/page_host.dart';
import '../../../../helpers/product_fixtures.dart';

/// 取出分類 chip 的文字樣式，用來判斷它有沒有亮著。
TextStyle? _chipStyle(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style;

/// 搜尋框目前是否有 focus（有 focus 才會叫出鍵盤）。
bool _searchHasFocus(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

void main() {
  group('商品列表頁', () {
    testWidgets('顯示搜尋框、中文分類與商品內容，點擊可進入詳情頁',
        (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(hostApp(stubApiClient()));
      await tester.pumpAndSettle();

      // AppBar 的 title 是搜尋框，不再是純文字標題。
      expect(find.byType(ProductSearchBar), findsOneWidget);
      expect(find.text('測試商品'), findsOneWidget);
      // 折扣後價格與加刪除線的原價同時出現，格式為 NT$ + 千分位 + 兩位小數。
      expect(find.text('NT\$8.94'), findsOneWidget);
      expect(find.text('NT\$9.99'), findsOneWidget);
      expect(find.text('有貨'), findsOneWidget);
      // 分類列：「全部」+ 由裸陣列解析出來、且已轉成中文的分類。
      expect(find.text('全部'), findsOneWidget);
      expect(find.text('美妝'), findsOneWidget);
      expect(find.text('女性上衣'), findsOneWidget);
      // total 只有 1 筆，頁尾應立刻顯示載完。
      expect(find.text('已顯示全部 1 項商品'), findsOneWidget);
      // 沒有 brand 的商品不得顯示 null。
      expect(find.textContaining('null'), findsNothing);

      await tester.tap(find.text('測試商品'));
      await tester.pumpAndSettle();

      // 詳情頁首屏：標題區與底部操作列。
      expect(find.text('品牌：未提供'), findsOneWidget);
      expect(find.byType(ProductDetailActionBar), findsOneWidget);
      expect(find.text('加入購物車'), findsOneWidget);
    });

    testWidgets('切換版面：兩欄 Grid ↔ 單欄列表', (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(hostApp(stubApiClient()));
      await tester.pumpAndSettle();

      expect(find.byType(ProductGridCard), findsOneWidget);

      await tester.tap(find.byTooltip('切換為單欄列表'));
      await tester.pumpAndSettle();

      expect(find.byType(ProductListTile), findsOneWidget);
      expect(find.byType(ProductGridCard), findsNothing);

      await tester.tap(find.byTooltip('切換為兩欄檢視'));
      await tester.pumpAndSettle();

      expect(find.byType(ProductGridCard), findsOneWidget);
    });

    testWidgets('選分類會清空搜尋框，並改打分類端點', (WidgetTester tester) async {
      useMobileSurface(tester);
      final paths = <String>[];

      await tester.pumpWidget(hostApp(stubApiClient(requestedPaths: paths)));
      await tester.pumpAndSettle();
      expect(paths, ['/products']);

      await tester.enterText(find.byType(TextField), 'phone');
      await settleAfterDebounce(tester);

      expect(paths.last, searchPath);
      expect(find.text('phone'), findsOneWidget);

      await tester.tap(find.text('美妝'));
      await settleAfterDebounce(tester);

      expect(paths.last, '/products/category/beauty');
      // provider 清得掉條件但清不掉 TextEditingController，UI 必須自己清。
      expect(find.text('phone'), findsNothing);
      expect(_chipStyle(tester, '美妝')?.color, AppColors.primary);
    });

    testWidgets('輸入關鍵字會清掉已選分類，chip 跟著熄滅', (WidgetTester tester) async {
      useMobileSurface(tester);
      final paths = <String>[];

      await tester.pumpWidget(hostApp(stubApiClient(requestedPaths: paths)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('美妝'));
      await settleAfterDebounce(tester);

      expect(paths.last, '/products/category/beauty');
      expect(_chipStyle(tester, '美妝')?.color, AppColors.primary);

      await tester.enterText(find.byType(TextField), 'phone');
      await settleAfterDebounce(tester);

      // 改打搜尋端點，證明分類已從條件中移除（兩者互斥）。
      expect(paths.last, searchPath);
      // chip 的選中態以查詢條件為準，不是 widget 自己記的，所以會跟著熄滅。
      expect(_chipStyle(tester, '美妝')?.color, AppColors.textSecondary);
      expect(_chipStyle(tester, '全部')?.color, AppColors.primary);
    });

    testWidgets('連續打字只在停止輸入後發出一次搜尋請求', (WidgetTester tester) async {
      useMobileSurface(tester);
      final paths = <String>[];

      await tester.pumpWidget(hostApp(stubApiClient(requestedPaths: paths)));
      await tester.pumpAndSettle();
      paths.clear();

      for (final text in ['p', 'ph', 'pho', 'phon', 'phone']) {
        await tester.enterText(find.byType(TextField), text);
        await tester.pump(const Duration(milliseconds: 100));
      }

      // 還在 debounce 期間，一個請求都不該發出。
      expect(paths, isEmpty);

      await settleAfterDebounce(tester);

      expect(paths, [searchPath]);
    });

    testWidgets('骨架畫面要跟著目前版面走', (WidgetTester tester) async {
      useMobileSurface(tester);
      // 延遲回應才觀察得到 loading 狀態。
      final client =
          stubApiClient(responseDelay: const Duration(milliseconds: 300));

      await tester.pumpWidget(hostApp(client));
      await tester.pump();

      // 預設兩欄，骨架也是兩欄。
      expect(find.byType(ProductGridSkeleton), findsOneWidget);
      expect(find.byType(ProductListSkeleton), findsNothing);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.byType(ProductGridCard), findsOneWidget);

      await tester.tap(find.byTooltip('切換為單欄列表'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductListTile), findsOneWidget);

      // 換條件會建立新 provider，狀態是乾淨的 loading。
      await tester.tap(find.text('美妝'));
      await tester.pump();

      // 單欄模式的骨架不能長成兩欄。
      expect(find.byType(ProductListSkeleton), findsOneWidget);
      expect(find.byType(ProductGridSkeleton), findsNothing);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.byType(ProductListTile), findsOneWidget);
    });

    testWidgets('點搜尋框以外的地方會取消 focus 收起鍵盤', (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(hostApp(stubApiClient()));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(_searchHasFocus(tester), isTrue);

      // 點頁尾的空白處：不是搜尋框、也不是任何按鈕。
      await tester.tap(find.text('已顯示全部 1 項商品'));
      await tester.pumpAndSettle();
      expect(_searchHasFocus(tester), isFalse);
    });

    testWidgets('點商品卡與分類 chip 的行為不被收鍵盤的手勢搶走',
        (WidgetTester tester) async {
      useMobileSurface(tester);
      final paths = <String>[];

      await tester.pumpWidget(hostApp(stubApiClient(requestedPaths: paths)));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(_searchHasFocus(tester), isTrue);

      // 分類 chip：外層的 GestureDetector 較淺，手勢競技場裡輸給 InkWell。
      await tester.tap(find.text('美妝'));
      await tester.pumpAndSettle();
      expect(paths.last, '/products/category/beauty');
      expect(_searchHasFocus(tester), isFalse);

      // 商品卡仍然點得進詳情頁。
      await tester.tap(find.text('測試商品'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductDetailActionBar), findsOneWidget);
    });

    testWidgets('搜尋不到商品時顯示關鍵字，且仍可下拉刷新', (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(hostApp(stubApiClient(emptySearchResults: true)));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'zzzzz');
      await settleAfterDebounce(tester);

      expect(find.text('找不到符合「zzzzz」的商品'), findsOneWidget);
      // 內容不滿一屏也必須能下拉刷新，靠的是顯式指定的 physics。
      final scrollView =
          tester.widget<CustomScrollView>(find.byType(CustomScrollView));
      expect(scrollView.physics, isA<AlwaysScrollableScrollPhysics>());
      expect(find.byType(RefreshIndicator), findsOneWidget);
    });
  });

  group('商品列表頁的邊界狀況', () {
    // 超長標題（40 字）+ 七位數價格：兩者都是最容易撐破版面的輸入。
    const longTitle = '超級長的商品標題用來測試截斷行為這串字剛好有四十個中文字元共計四十字元喔喔喔';

    testWidgets('320 寬 + 超長標題 + 七位數價格，兩種版面都不 overflow',
        (WidgetTester tester) async {
      useSmallSurface(tester);

      await tester.pumpWidget(
        hostApp(
          stubApiClient(
            product: productJson(title: longTitle, price: 1234567.5),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ProductGridCard), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('切換為單欄列表'));
      await tester.pumpAndSettle();

      expect(find.byType(ProductListTile), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('折扣不到 0.5% 時不顯示「-0%」角標', (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(
        hostApp(stubApiClient(product: productJson(discountPercentage: 0.4))),
      );
      await tester.pumpAndSettle();

      expect(find.text('-0%'), findsNothing);
      // 一般折扣則要顯示。
      expect(find.byType(ProductGridCard), findsOneWidget);
    });
  });
}
