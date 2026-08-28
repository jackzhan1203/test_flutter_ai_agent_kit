# Widget 測試

驗畫面渲染與使用者互動。用 `testWidgets()`，拿到的 `tester` 是操作介面。

**先問一句**：這件事能不能用 provider 測試驗？能的話就別開 widget 測試 ——
它慢、脆、且失敗訊息比較難讀。widget 測試留給「畫面呈現」與「互動接線」本身。

## 基礎骨架

把 pump 抽成 helper，每個測試共用同一組 override：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_app/todo/todo.dart';

class MockTodoRepository extends Mock implements TodoRepository {}

void main() {
  late MockTodoRepository repo;

  setUp(() => repo = MockTodoRepository());

  Future<void> pumpPage(WidgetTester tester) => tester.pumpWidget(
        ProviderScope(
          overrides: [todoRepositoryProvider.overrideWithValue(repo)],
          retry: (retryCount, error) => null,
          child: const MaterialApp(home: TodoListPage()),
        ),
      );

  testWidgets('顯示待辦標題', (tester) async {
    when(() => repo.fetchTodos())
        .thenAnswer((_) async => [const Todo(id: '1', title: '買牛奶')]);

    await pumpPage(tester);
    await tester.pump();

    expect(find.text('買牛奶'), findsOneWidget);
  });
}
```

`MaterialApp` 幾乎一定要包 —— 少了它，任何用到 `Theme`、`Directionality`、
`Navigator`、`Material` 的元件都會在執行期爆錯。

**`ProviderScope` 同樣要關 retry**，理由與 provider 測試相同。

## pump 的三種用法

| 呼叫 | 效果 |
|---|---|
| `tester.pumpWidget(w)` | 首次建構並繪製一幀 |
| `tester.pump()` | 再繪製一幀（處理已完成的 microtask） |
| `tester.pump(Duration(...))` | 推進虛擬時間後再繪一幀（動畫、Timer） |
| `tester.pumpAndSettle()` | 反覆 pump 直到沒有待處理的幀 |

## AsyncValue 三態怎麼測

這是 widget 測試最常寫錯的地方：

```dart
testWidgets('loading 態必須在任何 pump 之前斷言', (tester) async {
  when(() => repo.fetchTodos())
      .thenAnswer((_) async => [const Todo(id: '1', title: '買牛奶')]);

  await pumpPage(tester);
  expect(find.byType(CircularProgressIndicator), findsOneWidget);  // ← 還沒 pump

  await tester.pump();                                             // ← 一次就進 data
  expect(find.byType(CircularProgressIndicator), findsNothing);
  expect(find.text('買牛奶'), findsOneWidget);
});

testWidgets('錯誤態顯示訊息', (tester) async {
  when(() => repo.fetchTodos()).thenThrow(const FormatException('壞掉了'));

  await pumpPage(tester);
  await tester.pump();

  expect(find.textContaining('載入失敗'), findsOneWidget);
});
```

**`pumpWidget` 之後、`pump()` 之前是 loading 態；一次 `pump()` 就到 data 或 error。**
用 `pumpAndSettle()` 驗 loading 一定失敗，因為它會直接跑到最終狀態。

## 常用 finder

```dart
find.text('買牛奶')                  // 完全相符
find.textContaining('牛奶')          // 部分相符
find.byType(ListTile)                // 型別
find.byKey(const ValueKey('1'))      // key（最穩，優先用）
find.byIcon(Icons.check)             // 圖示
find.widgetWithText(ListTile, '買牛奶')  // 組合條件
```

清單項目在待測 widget 上加 `key: ValueKey(item.id)`，測試就不必依賴文字內容，
改文案不會連帶弄紅測試。

## 常用 matcher

```dart
expect(find.byType(ListTile), findsOneWidget);        // 剛好 1 個
expect(find.byType(ListTile), findsNWidgets(3));      // 剛好 3 個
expect(find.byType(ListTile), findsAtLeastNWidgets(2)); // 至少 2 個
expect(find.text('不存在'), findsNothing);             // 0 個
```

`findsNWidgets(n)` 是**剛好** n 個，不是「至少」。要「至少」用 `findsAtLeastNWidgets`。

## 互動

```dart
await tester.tap(find.byKey(const ValueKey('1')));
await tester.pump();                              // 互動後一定要 pump 才會更新畫面

await tester.enterText(find.byType(TextField), '買牛奶');
await tester.drag(find.byType(ListView), const Offset(0, -300));
await tester.longPress(find.byType(ListTile));
await tester.scrollUntilVisible(find.text('第 50 項'), 300);
```

畫面上不只一個可捲動區域時（`TextField` 自己也算一個），`scrollUntilVisible`
會拋 `Bad state: Too many elements`，必須指明捲哪一個：

```dart
await tester.scrollUntilVisible(
  find.text('第 50 項'),
  300,
  scrollable: find.descendant(
    of: find.byKey(const Key('list')),
    matching: find.byType(Scrollable),
  ),
);
```

完整的互動測試：

```dart
testWidgets('點擊切換完成狀態', (tester) async {
  when(() => repo.fetchTodos())
      .thenAnswer((_) async => [const Todo(id: '1', title: '買牛奶')]);
  when(() => repo.toggle(any(), done: any(named: 'done')))
      .thenAnswer((_) async {});

  await pumpPage(tester);
  await tester.pump();

  expect(find.byIcon(Icons.circle_outlined), findsOneWidget);

  await tester.tap(find.byKey(const ValueKey('1')));
  await tester.pump();

  expect(find.byIcon(Icons.check), findsOneWidget);
  verify(() => repo.toggle('1')).called(1);
});
```

## 直接讀 provider 狀態

`tester.container()` 取得 widget 樹裡的 `ProviderContainer`：

```dart
expect(tester.container().read(todoListProvider).value, hasLength(1));
```

用來補畫面看不出來的狀態，不要拿它取代畫面斷言 —— widget 測試的重點是畫面。

## 取得 widget 實例

```dart
final tile = tester.widget<ListTile>(find.byKey(const ValueKey('1')));
expect(tile.enabled, isTrue);
```

## 錯誤模式

| 寫法 | 為什麼錯 | 正確作法 |
|---|---|---|
| 用 `pumpAndSettle()` 驗 loading | 會跑到最終狀態，loading 早就消失 | `pumpWidget` 後直接斷言 |
| `await Future.delayed(...)` 等非同步 | FakeAsync 下**永不完成**，測試 timeout | `await tester.pump()` |
| `addTearDown(tester.binding.setSurfaceSize(null))` | 傳的是 Future 不是 callback，型別錯誤且當場執行 | `addTearDown(() => tester.binding.setSurfaceSize(null))` |
| `if (finder.evaluate().isNotEmpty) expect(...)` | 找不到時整段跳過，測試「什麼都沒驗到卻綠燈」 | 無條件斷言 |
| 期望「至少 n 個」卻用 `findsNWidgets(n)` | 它是剛好 n 個 | `findsAtLeastNWidgets(n)` |
| `tester.getSemantics(...)` 直接呼叫 | 語意樹沒啟用會拋 `StateError` | 先 `tester.ensureSemantics()` |
| 互動後忘記 `pump()` | 畫面還停在互動前，斷言必紅 | 每次互動後 `await tester.pump()` |
| 斷言 `find.byType(Column)` 之類的佈局結構 | 換個佈局就紅，抓不到真 bug | 斷言使用者看得到的文字與圖示 |
| 忘記包 `ProviderScope` | provider 讀不到，拋 `UnimplementedError` 或找不到 provider | 用 `pumpPage` helper 統一包 |

## 有 pumpAndSettle 就會卡住的情況

畫面上有**無限循環動畫**（例如常駐的 `CircularProgressIndicator`）時，
`pumpAndSettle()` 永遠等不到「沒有待處理的幀」，會 timeout。
這種情況改用固定次數的 `pump()`：

```dart
await tester.pump();
await tester.pump(const Duration(milliseconds: 100));
```
