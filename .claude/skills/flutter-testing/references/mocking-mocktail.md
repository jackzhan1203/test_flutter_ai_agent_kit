# mocktail 假物件

`dev_dependencies` 加 `mocktail`。**不需要 codegen**，也不需要 `build_runner`。

```dart
import 'package:mocktail/mocktail.dart';

class MockTodoRepository extends Mock implements TodoRepository {}
```

被測型別是普通 class 也能 mock，不必為了測試先抽介面。

## 語法核心：全部都是閉包

mocktail 與 mockito 最大的差異——`when` 與 `verify` 收的是 `() => ...` 閉包：

```dart
when(() => repo.fetchTodos()).thenAnswer((_) async => [todo]);
verify(() => repo.fetchTodos()).called(1);
```

寫成 `when(repo.fetchTodos())`（少了 `() =>`）會編譯失敗。這是從 mockito 抄範例時
最常見的錯誤來源。

## 回傳與拋出

```dart
when(() => repo.fetchTodos()).thenAnswer((_) async => [todo]); // 非同步回傳
when(() => calc.add(1, 2)).thenReturn(3);                      // 同步回傳
when(() => repo.fetchTodos()).thenThrow(const FormatException('壞掉了'));
```

**`thenThrow` 是同步拋出**，即使方法簽名回傳 `Future`。所以：

```dart
when(() => repo.fetchTodos()).thenThrow(const FormatException('壞掉了'));

// ✅ 用閉包形式 —— 例外在呼叫當下就丟出來
await expectLater(() => repo.fetchTodos(), throwsA(isA<FormatException>()));

// ❌ 求值引數時就炸掉，expectLater 根本沒接到
await expectLater(repo.fetchTodos(), throwsA(isA<FormatException>()));
```

要模擬「Future 以失敗結束」（多數真實情境）用 `thenAnswer` 內 throw：

```dart
when(() => repo.fetchTodos())
    .thenAnswer((_) async => throw const FormatException('壞掉了'));

await expectLater(repo.fetchTodos(), throwsA(isA<FormatException>()));
```

## 引數匹配

```dart
when(() => repo.toggle(any(), done: any(named: 'done'))).thenAnswer((_) async {});
when(() => repo.save(any(that: isA<Todo>()))).thenAnswer((_) async {});
```

具名參數**必須**用 `any(named: '參數名')`，字串要跟參數名一字不差。

### registerFallbackValue：只有一種情況需要

| 參數型別 | 需要註冊嗎 |
|---|---|
| 基本型別（`String`、`int`、`bool`） | 不需要 |
| 可空基本型別（`bool?`） | 不需要 |
| **可空**自訂型別（`Todo?`） | **不需要** |
| **非可空**自訂型別（`Todo`） | **需要** |

漏了會拋：`Bad state: A test tried to use any or captureAny on a parameter of type
Todo, but registerFallbackValue was not previously called`。

```dart
class FakeTodo extends Fake implements Todo {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeTodo());
  });

  test('非可空自訂型別', () async {
    when(() => repo.save(any())).thenAnswer((_) async {});
    await repo.save(const Todo(id: '1', title: '買牛奶'));
    verify(() => repo.save(any())).called(1);
  });
}
```

`Fake` 只是個佔位物件，mocktail 不會真的呼叫它的方法，所以不用實作任何東西。

## 驗證呼叫

```dart
verify(() => repo.fetchTodos()).called(1);          // 剛好一次
verify(() => repo.save(any())).called(greaterThan(1));
verifyNever(() => repo.toggle('2', done: any(named: 'done')));

verifyInOrder([                                      // 呼叫順序
  () => repo.fetchTodos(),
  () => repo.save(any()),
]);
```

取出實際傳入的引數：

```dart
when(() => repo.save(any())).thenAnswer((_) async {});

await repo.save(const Todo(id: '1', title: '買牛奶'));
await repo.save(const Todo(id: '2', title: '繳電費'));

final captured = verify(() => repo.save(captureAny())).captured;
expect(captured.map((t) => (t as Todo).id).toList(), ['1', '2']);
```

`verify` 會**清掉已驗證的呼叫記錄**，所以同一個 stub 連續 `verify` 兩次，
第二次會是零次。要重複檢查就先把 `captured` 存起來。

## 依序回傳不同結果

mocktail **不支援** `.thenReturn(a).thenReturn(b)` 鏈式寫法（`thenReturn` 回傳 void）。
用 `thenAnswer` 配計數器：

```dart
var callCount = 0;
when(() => repo.fetchTodos()).thenAnswer((_) async {
  callCount++;
  return callCount == 1 ? [] : [const Todo(id: '1', title: '買牛奶')];
});

expect(await repo.fetchTodos(), isEmpty);
expect(await repo.fetchTodos(), hasLength(1));
```

## reset

```dart
reset(repo);   // 清掉所有 stub 與呼叫記錄
```

一般不需要——在 `setUp` 內重新 `MockTodoRepository()` 更乾淨，也不會漏掉。

## 什麼時候該手寫 fake 而不是 mock

假物件**需要記住狀態**時，手寫比一連串 `when` 好讀：

```dart
class FakeTodoRepository implements TodoRepository {
  final _store = <String, Todo>{};

  @override
  Future<List<Todo>> fetchTodos() async => _store.values.toList();

  @override
  Future<void> save(Todo todo) async => _store[todo.id] = todo;

  @override
  Future<void> toggle(String id, {bool? done}) async {
    final t = _store[id];
    if (t != null) _store[id] = t.copyWith(done: done ?? !t.done);
  }
}
```

判準：**只驗「有沒有被呼叫、帶什麼參數」用 mock；需要「存進去再讀出來」用 fake。**
兩者可以並存在同一個專案，不必二選一。

## 錯誤模式

| 寫法 | 為什麼錯 |
|---|---|
| `when(repo.fetchTodos())` | 少了 `() =>`，編譯失敗 |
| `when(...).thenReturn(a).thenReturn(b)` | mocktail 不支援鏈式序列回傳 |
| `expectLater(repo.f(), ...)` 搭配 `thenThrow` | `thenThrow` 同步拋出，引數求值時就炸 |
| `any(named: 'Done')` | 大小寫要與參數名完全一致 |
| 對每個 getter 都 `when` | 沒被呼叫的 stub 是雜訊，只 stub 測試真正會走到的 |
| mock 自己專案的 model | model 是資料不是依賴，直接 `const Todo(...)` 建 |
