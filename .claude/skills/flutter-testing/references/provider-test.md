# Provider 測試（Riverpod 3）

驗 provider / Notifier 的狀態與行為。不需要 widget，用 `test()` 就夠。

## 容器 helper

每個測試檔都經由同一個 helper 建容器：

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderException;

ProviderContainer createContainer({List<Override> overrides = const []}) {
  return ProviderContainer.test(
    overrides: overrides,
    retry: (retryCount, error) => null,
  );
}
```

三個關鍵：

1. **`ProviderContainer.test()` 會在測試結束自動釋放**，不要再寫
   `addTearDown(container.dispose)`。
2. **`retry` 必須關掉。** Riverpod 3 預設會自動重試失敗的 provider（200ms 起、
   每次倍增到 6.4 秒）。不關的話 `await container.read(p.future)` **永遠不會返回**，
   狀態卡在 `isLoading=true` 且 `hasError=true`，測試掛到 30 秒 timeout。
3. **`Override` 與 `ProviderException` 不在 `flutter_riverpod.dart` 主 barrel**，
   要另外 `import 'package:flutter_riverpod/misc.dart'`。少了這行 `List<Override>`
   會編譯失敗（`Type 'Override' not found`）。

## 換掉依賴

```dart
// 換成假物件
todoRepositoryProvider.overrideWithValue(repo)

// 換成自訂建構邏輯
todoRepositoryProvider.overrideWith((ref) => FakeTodoRepository())
```

## 讀取狀態

```dart
test('成功時取得資料', () async {
  when(() => repo.fetchTodos())
      .thenAnswer((_) async => [const Todo(id: '1', title: '買牛奶')]);

  final container = createContainer(
    overrides: [todoRepositoryProvider.overrideWithValue(repo)],
  );

  expect(
    await container.read(todoListProvider.future),
    [const Todo(id: '1', title: '買牛奶')],
  );
});
```

- `container.read(p)` → 當下的 `AsyncValue`（不等待）
- `await container.read(p.future)` → 等非同步完成後的值
- `container.read(p.notifier)` → Notifier 本身，用來呼叫它的方法

## 錯誤怎麼傳上來

Riverpod 3 有時會把錯誤包進 `ProviderException`。**決定因素是錯誤來源，不是存取方式**：

| 錯誤來源 | `AsyncValue.error` | `await ...future` | `.requireValue` |
|---|---|---|---|
| provider **自己** `build()` 內拋出 | 原始例外 | 原始例外 | `ProviderException` |
| 來自**依賴的** provider | `ProviderException` | `ProviderException` | `ProviderException` |

```dart
test('provider 自己拋錯：拿到原始例外', () async {
  when(() => repo.fetchTodos()).thenThrow(const FormatException('壞掉了'));

  final container = createContainer(
    overrides: [todoRepositoryProvider.overrideWithValue(repo)],
  );

  await expectLater(
    container.read(todoListProvider.future),
    throwsA(isA<FormatException>()),
  );
  expect(container.read(todoListProvider).error, isA<FormatException>());
});

test('錯誤來自依賴的 provider：被包一層', () async {
  // 不 override todoRepositoryProvider，它自己會拋
  final container = createContainer();

  expect(container.read(todoListProvider).error, isA<ProviderException>());
});
```

要取出被包住的原始例外用 `.exception`：

```dart
final error = container.read(todoListProvider).error;
if (error is ProviderException) {
  expect(error.exception, isA<UnimplementedError>());
}
```

斷言錯誤時**先想清楚錯誤是誰丟的**，否則型別會對不上。

## 觀察狀態變化序列

```dart
test('loading 之後才是 data', () async {
  when(() => repo.fetchTodos())
      .thenAnswer((_) async => [const Todo(id: '1', title: '買牛奶')]);

  final container = createContainer(
    overrides: [todoRepositoryProvider.overrideWithValue(repo)],
  );

  final states = <AsyncValue<List<Todo>>>[];
  container.listen(
    todoListProvider,
    (previous, next) => states.add(next),
    fireImmediately: true,
  );

  await container.read(todoListProvider.future);

  expect(states.first, isA<AsyncLoading<List<Todo>>>());
  expect(states.last.value, hasLength(1));
});
```

`fireImmediately: true` 才收得到訂閱當下的狀態；沒加的話 loading 態會漏掉。

## 測 Notifier 上的方法

```dart
test('toggle 就地翻轉完成狀態', () async {
  when(() => repo.fetchTodos())
      .thenAnswer((_) async => [const Todo(id: '1', title: '買牛奶')]);
  when(() => repo.toggle(any(), done: any(named: 'done')))
      .thenAnswer((_) async {});

  final container = createContainer(
    overrides: [todoRepositoryProvider.overrideWithValue(repo)],
  );
  await container.read(todoListProvider.future);   // 先讓初始狀態就緒

  await container.read(todoListProvider.notifier).toggle('1');

  expect(container.read(todoListProvider).value!.single.done, isTrue);
  verify(() => repo.toggle('1')).called(1);
});
```

呼叫方法前**一定要先 `await ...future`**，否則 Notifier 的 `build()` 還沒完成，
`state.value` 是 null，方法會提早 return。

`AsyncValue` 取值用 `.value`（可空）或 `.requireValue`（錯誤態會拋
`ProviderException`）。**Riverpod 3 已移除 `valueOrNull`**。

## 換掉整個 Notifier

待測目標不是這個 Notifier、只是需要它產出特定狀態時：

```dart
class FakeTodoListNotifier extends TodoListNotifier {
  @override
  Future<List<Todo>> build() async => [const Todo(id: 'x', title: '假資料')];
}

test('整個 Notifier 換成假的', () async {
  final container = createContainer(
    overrides: [todoListProvider.overrideWith(FakeTodoListNotifier.new)],
  );

  expect((await container.read(todoListProvider.future)).single.title, '假資料');
});
```

直接繼承真的 Notifier 覆寫 `build()` 最簡單。真的需要 `when` / `verify` 時才用
mocktail 版本——注意**必須繼承基底類別，不能只 implements**：

```dart
class MockTodoListNotifier extends AsyncNotifier<List<Todo>>
    with Mock
    implements TodoListNotifier {}

final mock = MockTodoListNotifier();
when(() => mock.build()).thenAnswer((_) async => [const Todo(id: 'x', title: '假')]);

final container = createContainer(
  overrides: [todoListProvider.overrideWith(() => mock)],
);
```

**優先換掉 repository / service 而不是 Notifier** —— 換 Notifier 等於把要驗的邏輯
一起換掉了，測試就只是在驗假物件。
