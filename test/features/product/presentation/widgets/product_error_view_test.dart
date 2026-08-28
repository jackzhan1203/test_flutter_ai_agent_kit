import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_error_view.dart';

/// provider 以 `Exception(繁體中文訊息)` 表達失敗，`toString()` 會多一段
/// `Exception: ` 前綴。這個函式負責把它去掉 ——
/// 少了它，使用者會在畫面上看到「Exception: 找不到資料」。
void main() {
  group('productErrorMessage', () {
    test('去掉 Exception 前綴，留下資料層給的中文訊息', () {
      expect(productErrorMessage(Exception('找不到資料')), '找不到資料');
      expect(
        productErrorMessage(Exception('網路連線異常，請檢查網路狀態')),
        '網路連線異常，請檢查網路狀態',
      );
    });

    test('訊息含冒號或空白時只去掉開頭那一段前綴', () {
      expect(
        productErrorMessage(Exception('伺服器發生錯誤，請稍後再試：500')),
        '伺服器發生錯誤，請稍後再試：500',
      );
    });

    test('非預期的例外型別退回兜底訊息，不外洩技術細節', () {
      // StateError 的 toString 是「Bad state: ...」，直接顯示就是英文技術訊息。
      expect(productErrorMessage(StateError('bad state')), '發生錯誤，請稍後再試');
      expect(productErrorMessage(ArgumentError('boom')), '發生錯誤，請稍後再試');
      expect(productErrorMessage('純字串錯誤'), '發生錯誤，請稍後再試');
    });

    test('只有前綴而沒有訊息時也退回兜底，不顯示空白', () {
      // 空白訊息會讓錯誤畫面只剩一顆重試鈕，使用者不知道發生什麼事。
      expect(productErrorMessage(Exception('')), '發生錯誤，請稍後再試');
    });
  });

  group('ProductErrorView', () {
    Widget host({required Object error, required VoidCallback onRetry}) {
      return MaterialApp(
        home: Scaffold(
          body: ProductErrorView(error: error, onRetry: onRetry),
        ),
      );
    }

    testWidgets('顯示中文訊息與重試按鈕', (WidgetTester tester) async {
      await tester.pumpWidget(
        host(error: Exception('找不到資料'), onRetry: () {}),
      );

      expect(find.text('找不到資料'), findsOneWidget);
      expect(find.text('重試'), findsOneWidget);
      // 例外類別名不得出現在畫面上。
      expect(find.textContaining('Exception'), findsNothing);
    });

    testWidgets('點重試會呼叫 onRetry', (WidgetTester tester) async {
      var retried = 0;
      await tester.pumpWidget(
        host(error: Exception('找不到資料'), onRetry: () => retried++),
      );

      await tester.tap(find.text('重試'));
      await tester.pump();

      expect(retried, 1);
    });

    testWidgets('非預期的例外只顯示兜底訊息', (WidgetTester tester) async {
      await tester.pumpWidget(
        host(error: StateError('bad state'), onRetry: () {}),
      );

      expect(find.text('發生錯誤，請稍後再試'), findsOneWidget);
      expect(find.textContaining('Bad state'), findsNothing);
    });
  });
}
