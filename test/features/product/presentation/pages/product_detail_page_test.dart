import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/pages/product_detail_page.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_detail_action_bar.dart';

import '../../../../helpers/page_host.dart';
import '../../../../helpers/product_fixtures.dart';

void main() {
  group('商品詳情頁', () {
    testWidgets('顯示商品資訊與評論日期', (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(
        hostPage(
          apiClient: stubApiClient(),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();

      // 標題出現兩次：沉浸式 AppBar 收合後才顯示的那份（此時透明度為 0，
      // 但仍在 widget tree 內）與標題區的那份。
      expect(find.text('測試商品'), findsNWidgets(2));
      // 品牌已拆到標題區。
      expect(find.text('品牌：未提供'), findsOneWidget);
      expect(find.text('庫存 99 件'), findsOneWidget);
      expect(find.text('測試用的商品描述'), findsOneWidget);

      // 規格與評論在下方，捲下去再驗。
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();

      expect(find.text('寬 15.14 × 高 13.08 × 深 22.99'), findsOneWidget);
      // 分類已拆到商品資訊區，並轉成中文。
      expect(find.text('美妝'), findsOneWidget);
      expect(find.text('王小明'), findsOneWidget);
      // 評論日期需為 yyyy/MM/dd。
      expect(find.text('2025/04/30'), findsOneWidget);
      expect(find.textContaining('null'), findsNothing);
    });

    testWidgets('往下捲動不會拋例外，底部操作列仍在', (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(
        hostPage(
          apiClient: stubApiClient(),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();

      // 沉浸式 SliverAppBar 的收合進度是用 SliverLayoutBuilder 算的，
      // 這裡實際捲動一次確認 pinned header 在該組合下正常運作。
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();

      // 收合後 pinned 的標題列仍在（標題區可能還留在 cacheExtent 內，
      // 所以不去數幾份，只確認標題沒有消失）。
      expect(find.text('測試商品'), findsWidgets);
      expect(find.byType(ProductDetailActionBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('查無商品時顯示找不到資料，不出現技術訊息', (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(
        hostPage(
          apiClient: notFoundApiClient(),
          page: const ProductDetailPage(productId: 999),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('找不到資料'), findsOneWidget);
      expect(find.text('重試'), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      // 載入失敗時仍要有一個帶返回鈕的標題列，不能把使用者困在白畫面。
      expect(find.text('商品詳情'), findsOneWidget);
      // 沒有商品資料就不掛底部操作列。
      expect(find.byType(ProductDetailActionBar), findsNothing);
    });
  });

  group('商品詳情頁的邊界狀況', () {
    // 超長標題（40 字）+ 七位數價格：兩者都是最容易撐破版面的輸入。
    const longTitle = '超級長的商品標題用來測試截斷行為這串字剛好有四十個中文字元共計四十字元喔喔喔';

    testWidgets('320 寬詳情頁 + 超長標題 + 七位數價格不 overflow',
        (WidgetTester tester) async {
      useSmallSurface(tester);

      await tester.pumpWidget(
        hostPage(
          apiClient: stubApiClient(
            product: productJson(title: longTitle, price: 1234567.5),
          ),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('已售完商品的兩顆主按鈕停用，「立即購買」改成「已售完」',
        (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(
        hostPage(
          apiClient: stubApiClient(
            product: productJson(availabilityStatus: 'Out of Stock'),
          ),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('立即購買'), findsNothing);
      // 庫存標籤與主按鈕各一份。
      expect(find.text('已售完'), findsNWidgets(2));

      final taps = tester.widgetList<InkWell>(
        find.descendant(
          of: find.byType(ProductDetailActionBar),
          matching: find.byType(InkWell),
        ),
      );
      // 客服與收藏仍可按，加入購物車與立即購買停用。
      expect(taps.where((w) => w.onTap == null).length, 2);
    });

    testWidgets('images 為空時退回 thumbnail，不拋 RangeError',
        (WidgetTester tester) async {
      useMobileSurface(tester);

      await tester.pumpWidget(
        hostPage(
          apiClient: stubApiClient(product: productJson(images: const [])),
          page: const ProductDetailPage(productId: 1),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PageView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
