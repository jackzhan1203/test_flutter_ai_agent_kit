# 單元測試

驗純函式、model、轉換邏輯 —— 不需要 widget、不需要 provider 的一切。
用 `test()`；即使是純 Dart 邏輯，Flutter 專案一律 import `package:flutter_test/flutter_test.dart`
（它再匯出 `package:test`，兩邊 API 相同，省得一個專案兩種 import）。

## 基礎骨架

一段包含 `group` / `setUp` / `test` / `expect` 的完整可跑範例：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/todo/todo.dart';

void main() {
  group('remainingCount', () {
    late List<Todo> todos;

    setUp(() {
      todos = const [
        Todo(id: '1', title: '買牛奶'),
        Todo(id: '2', title: '繳電費', done: true),
      ];
    });

    test('只計算未完成的項目', () {
      expect(remainingCount(todos), 1);
    });
  });
}
```

`setUp` 在**每個** `test` 前重跑一次，所以各測試拿到的是全新資料，不會互相污染。
需要清理資源時用 `tearDown`；整個檔案只做一次的準備用 `setUpAll`。

## 常用 matcher

不是完整清單，是實際最常用的幾個：

```dart
expect(todo.title, equals('買牛奶'));   // 相等（直接寫 '買牛奶' 亦可）
expect(todo, isA<Todo>());              // 型別
expect(todo.done, isFalse);             // isTrue / isFalse
expect(todo.title, isNotNull);          // isNull / isNotNull
expect(todo.title, contains('牛奶'));   // 子字串或集合包含
expect([todo], hasLength(1));           // 長度
expect(<Todo>[], isEmpty);              // isEmpty / isNotEmpty
expect(count, greaterThan(0));          // 數值比較
```

## 例外測試

```dart
test('空清單拋 ArgumentError', () {
  expect(() => remainingCount([]), throwsArgumentError);
});

test('可進一步斷言例外的欄位', () {
  expect(
    () => remainingCount([]),
    throwsA(
      isA<ArgumentError>()
          .having((e) => e.message, 'message', contains('不可為空')),
    ),
  );
});
```

`throwsA` 收的是**閉包**，不是呼叫結果。`having` 可以層層疊加，用來驗例外攜帶的欄位
（錯誤碼、訊息、型別），比只驗型別精確得多。

## 非同步

```dart
test('await 之後再斷言', () async {
  final value = await Future<int>.value(42);
  expect(value, 42);
});

test('非同步例外', () async {
  Future<void> failing() async => throw const FormatException('壞掉了');

  await expectLater(failing(), throwsA(isA<FormatException>()));
});
```

**同步拋出用 `expect(() => f(), throwsA(...))`，非同步拋出用
`await expectLater(f(), throwsA(...))`** —— 差別在於例外是在呼叫當下就丟出來，
還是被包進 Future。判斷不出來時，兩種都試一次，看哪種綠。

## Stream

```dart
test('Stream 用 emitsInOrder', () {
  final stream = Stream<int>.fromIterable([1, 2, 3]);

  expect(stream, emitsInOrder([1, 2, 3, emitsDone]));
});
```

`emitsInOrder` 本身回傳 Future，寫在 `expect` 裡時測試框架會自動等待。
加 `emitsDone` 才會驗到「串流有正常結束」，漏了的話串流沒關也算過。

## 相等性：斷言物件之前先確認 `==`

Dart 預設用**同一性**比較物件。model 沒覆寫 `==` 時，兩個欄位完全相同的實例並不相等：

```dart
test('沒覆寫 == 的話這行會紅', () {
  expect(
    const Todo(id: '1', title: '買牛奶'),
    const Todo(id: '1', title: '買牛奶'),   // 只有 const 常數池才碰巧會過
  );
});
```

不使用 codegen 時要手寫：

```dart
@override
bool operator ==(Object other) =>
    other is Todo && other.id == id && other.title == title && other.done == done;

@override
int get hashCode => Object.hash(id, title, done);
```

這件事影響的不只單元測試 —— provider 測試裡的
`expect(await container.read(p.future), [Todo(...)])` 與 widget 測試的清單比對，
全都建立在 `==` 之上。斷言整個物件卻一直紅時，先確認 model 有沒有覆寫。

要避開這個依賴，就改斷言個別欄位：

```dart
final todo = (await container.read(todoListProvider.future)).single;
expect(todo.id, '1');
expect(todo.title, '買牛奶');
```

## 錯誤模式

| 寫法 | 為什麼錯 | 正確作法 |
|---|---|---|
| `expect(items[5], 6)` 之類直接對常數斷言 | 測的是測試自己寫的字面值，不是產品邏輯 | 斷言函式的輸出 |
| 一個 `test()` 塞五六個 `expect` 跨越多情境 | 第一個失敗後面就不跑，看不出真正壞在哪 | 一個情境一個 `test()` |
| `test('increment', ...)` | 名稱只說做什麼、沒說預期什麼 | `test('increment 後 value 加一', ...)` |
| 用 `Stopwatch` 斷言執行時間 | 依賴機器負載，必然 flaky | 驗行為，不驗耗時 |
| 在 `test()` 內 `await Future.delayed` 等非同步完成 | 拖慢測試且不可靠 | `await` 那個 Future 本身 |

## 測試命名

檔案：`lib/todo/todo.dart` → `test/todo/todo_test.dart`。

測試名稱寫成「**條件 + 預期結果**」，不要只寫方法名：

```dart
test('空清單拋 ArgumentError', () {});        // 好
test('done 為 true 時不列入未完成數', () {});  // 好
test('remainingCount', () {});                // 不好
```

紅燈時測試名稱就是錯誤報告的第一行，寫清楚能省下開檔案看程式碼的時間。
