---
name: flutter-provider
description: "Riverpod 3 手寫 provider 規範（不使用 codegen）。Use when: 建立 provider、Notifier、AsyncNotifier、StreamNotifier、狀態管理、ref.watch、ref.read、ref.invalidate、跨頁共享狀態、非同步資料、表單狀態。單一 Widget 內部狀態請直接用 StatefulWidget + setState。"
---

# Riverpod Provider

檔案位置與命名見專案 `docs/architecture.md` 的命名對照表。

## 先判斷要不要用 Riverpod

**單一 Widget 內、離開頁面就沒意義的短暫狀態** —— 展開收合、tab index、動畫進度、
`TextEditingController` —— 直接用 `StatefulWidget` + `setState`，**不要建 provider**。

跨 Widget 共享、非同步資料、需要在多處失效重取的狀態，才用 Riverpod。

## 型別選擇

| 情境 | 型別 |
|---|---|
| 非同步資料（打 API／讀 DB），一次取回 | `AsyncNotifier` + `AsyncNotifierProvider.autoDispose` |
| 持續性資料流（Firestore snapshots、WebSocket） | `StreamNotifier` + `StreamNotifierProvider.autoDispose` |
| 同步 UI 狀態（篩選條件、表單、選取項目） | `Notifier<StateClass>` + `NotifierProvider` |
| 純依賴注入（service、設定物件） | `Provider` |

## 核心規則

1. 全部手寫，禁 `riverpod_annotation` / `riverpod_generator`。
2. 預設加 `autoDispose`；只有真正需要跨頁存活的狀態才不加。
3. 需要響應變化用 `ref.watch`；事件 callback 內一次性取值用 `ref.read`。
4. **禁在 `build()` 內用 `ref.read`。**
5. 資料層回傳的 `Result` 一律用 `fold` 分支；失敗時 `throw Exception(message)` 讓 `AsyncValue` 進入 error 狀態，由 UI 統一顯示。
6. 需要取消的資源（`CancelToken`、`StreamSubscription`）在 `build()` 內建立，並用 `ref.onDispose` 清理。
7. provider 變數命名 `<name>Provider`；狀態類別若是自訂 class，必須 immutable 且有 `copyWith`。

## 完整範例

```dart
class NoticeListNotifier extends AsyncNotifier<List<Notice>> {
  @override
  Future<List<Notice>> build() async {
    final service = ref.read(noticeApiServiceProvider);

    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);

    final result = await service.getNotices(cancelToken: cancelToken);

    return result.fold(
      onSuccess: (notices) => notices,
      onFailure: (message, code) => throw Exception(message),
    );
  }

  /// 置頂／取消置頂，成功後就地更新狀態，不重打整份列表。
  Future<void> togglePin(String id) async {
    final current = state.valueOrNull;
    if (current == null) return;

    state = AsyncValue.data([
      for (final n in current)
        if (n.id == id) n.copyWith(isPinned: !n.isPinned) else n,
    ]);
  }
}

final noticeListProvider =
    AsyncNotifierProvider.autoDispose<NoticeListNotifier, List<Notice>>(
  NoticeListNotifier.new,
);
```

`CancelToken` 是 REST (dio) 專屬。Firebase 用 Stream 訂閱、本地儲存無需取消 ——
兩者的 provider 寫法見 `references/patterns.md`。`AsyncNotifier` + `fold` 的骨架三種後端共用。

## 禁止事項

1. 禁 provider 直接呼叫 `ApiClient` / dio / Firestore —— 一律經過資料層 service。
2. 禁 provider 內出現 `BuildContext`、`Navigator`、`showDialog`。
3. 禁在 `build()` 內 `ref.read`。
4. 禁把 `Result` 原封不動暴露給 UI —— provider 的狀態型別是 `List<Notice>`，不是 `Result<List<Notice>>`。
5. 禁在 provider 內做 UI 格式化（日期顯示格式、金額千分位屬於 UI 層）。

## 更多情境

Stream 版 provider、跨 provider 組合、`select` 選擇性監聽、family 參數、表單狀態、手動刷新
—— 見 `references/patterns.md`。
