---
name: flutter-testing
description: "Flutter 測試撰寫與修復（Riverpod 3 + mocktail，不使用 codegen）。Use when: 寫測試、單元測試、unit test、widget test、元件測試、provider 測試、Notifier 測試、mock、mocktail、假物件、test double、ProviderContainer、ProviderScope override、WidgetTester、pumpWidget、pumpAndSettle、finder 找不到 widget、flutter test 失敗、測試紅燈、測試卡住 timeout、如何驗證這段邏輯。"
---

# Flutter 測試

測試檔放 `test/`，**目錄結構鏡射專案當前的 `lib/`**，檔名 `<被測檔名>_test.dart`；
不預設架構取向。假物件一律用 **mocktail**（`dev_dependencies` 加，免 codegen）。

## 先判斷要測哪一層

| 要驗的東西 | 型別 | 換掉誰 | 讀哪份 |
|---|---|---|---|
| 純函式、model、轉換邏輯 | `test()` | 不用換 | `references/unit-test.md` |
| Service / Repository 的行為 | `test()` | 它的依賴（mocktail） | `references/mocking-mocktail.md` |
| Provider / Notifier 的狀態 | `test()` | 它依賴的 provider（override） | `references/provider-test.md` |
| 畫面渲染與互動 | `testWidgets()` | 同上，包在 `ProviderScope` | `references/widget-test.md` |

由下往上選：能用 `test()` 驗的就不要開 `testWidgets()`。

## 共用設定

測試容器一律經由 helper 建立：

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

ProviderContainer createContainer({List<Override> overrides = const []}) {
  return ProviderContainer.test(
    overrides: overrides,
    retry: (retryCount, error) => null,
  );
}
```

三條沒有例外：

1. **一定要關 retry。** Riverpod 3 預設自動重試失敗的 provider，不關的話
   `await container.read(p.future)` **永不返回**，測試掛到 timeout。`ProviderScope` 同樣要關。
2. **`ProviderContainer.test()` 會自動釋放**，不要再寫 `addTearDown(container.dispose)`。
3. **`Override` 與 `ProviderException` 不在主 barrel**，需 `import 'package:flutter_riverpod/misc.dart'`。

## Workflow

- [ ] **Step 1 定位。** 讀待測程式碼，確認依賴從哪裡注入。
- [ ] **Step 2 選層。** 用上表決定型別，讀對應 reference。
- [ ] **Step 3 建檔。** 在 `test/` 鏡射 `lib/` 路徑建 `<name>_test.dart`。
- [ ] **Step 4 架假物件。** mocktail 換掉依賴；非可空自訂型別需 `registerFallbackValue`。
- [ ] **Step 5 實跑 `flutter test <路徑>`**，紅燈修到綠為止。

## 完整範例

待測（`lib/todo/todo_list_provider.dart`）：

```dart
class TodoListNotifier extends AsyncNotifier<List<Todo>> {
  @override
  Future<List<Todo>> build() => ref.read(todoRepositoryProvider).fetchTodos();
}
```

對應測試（`test/todo/todo_list_provider_test.dart`）：

```dart
class MockTodoRepository extends Mock implements TodoRepository {}

void main() {
  late MockTodoRepository repo;
  setUp(() => repo = MockTodoRepository());

  test('成功時取得資料', () async {
    when(() => repo.fetchTodos())
        .thenAnswer((_) async => [const Todo(id: '1', title: '買牛奶')]);

    final container = createContainer(
      overrides: [todoRepositoryProvider.overrideWithValue(repo)],
    );

    expect(await container.read(todoListProvider.future), hasLength(1));
    verify(() => repo.fetchTodos()).called(1);
  });
}
```

錯誤態、狀態變化序列、換掉整個 Notifier 的寫法見 `references/provider-test.md`。

## 不該測什麼

1. 單純的 getter、`copyWith`、`toString` —— 沒有邏輯就沒有值得驗的東西。
2. framework 與第三方套件本身（`setState` 會不會 rebuild、dio 會不會送請求）。
3. rebuild 次數、widget 樹內部結構 —— 實作細節，改寫法就紅，抓不到真 bug。
4. 私有方法 —— 測公開行為，私有方法會被順帶覆蓋。

## 禁止事項

1. 禁條件式斷言（先判斷 finder 是否為空再決定要不要 `expect`）—— 會「什麼都沒驗到卻綠燈」。
2. 禁在 `testWidgets` 內 `await Future.delayed(...)` —— FakeAsync 下永不完成；推進時間用 `tester.pump(duration)`。
3. 禁用 `pumpAndSettle` 驗 loading 態 —— 它會直接跳到最終狀態。
4. 禁在測試裡打真網路、讀真檔案、碰真資料庫。
5. 禁一個 `test()` 塞多個情境 —— 失敗時看不出是哪個壞了。

## 執行與驗證

`flutter test`（全部）／`flutter test <路徑>`（單檔）／`flutter test --name "<名稱>"`（單測）。
