# Provider 常用 Pattern

`SKILL.md` 的範例涵蓋最常見的「打一次 API 取回列表」。以下是其餘六種情況。

---

## 1. Stream 版 provider（Firebase 用）

資料庫變動要即時反映到畫面時，用 `StreamNotifier`。
資料層回傳的是 `Stream<Result<T>>`，在這裡 `fold` 成資料或拋出。

```dart
class NoticeWatchNotifier extends StreamNotifier<List<Notice>> {
  @override
  Stream<List<Notice>> build() {
    final service = ref.read(noticeFirestoreServiceProvider);

    return service.watchNotices().map(
          (result) => result.fold(
            onSuccess: (notices) => notices,
            onFailure: (message, code) => throw Exception(message),
          ),
        );
  }
}

final noticeWatchProvider =
    StreamNotifierProvider.autoDispose<NoticeWatchNotifier, List<Notice>>(
  NoticeWatchNotifier.new,
);
```

`StreamNotifier` 回傳的 Stream 由 Riverpod 自己訂閱與取消，
**不需要**手動存 `StreamSubscription`，也不需要 `ref.onDispose`。
UI 端一樣是 `AsyncValue`，`when` 的寫法與 `AsyncNotifier` 完全相同。

---

## 2. 跨 provider 組合

一個 provider 的輸入來自另一個 provider 時，用 `ref.watch` ——
被依賴的 provider 一變，這個 provider 自動重建。

```dart
class FilteredNoticeNotifier extends AsyncNotifier<List<Notice>> {
  @override
  Future<List<Notice>> build() async {
    final filter = ref.watch(noticeFilterProvider);   // watch：filter 一改就重算
    final notices = await ref.watch(noticeListProvider.future);

    return notices.where((n) {
      if (filter.onlyPinned && !n.isPinned) return false;
      if (filter.keyword.isEmpty) return true;
      return n.title.contains(filter.keyword);
    }).toList();
  }
}
```

`ref.watch(xProvider.future)` 可以在 `AsyncNotifier.build()` 內 await 另一個非同步 provider。

> **選 watch 還是 read：** 在 `build()` 內取「會變、且變了要重算」的東西 → `watch`；
> 取「只是拿來用一次的工具」（如 service）→ `read`。

---

## 3. select 選擇性監聽

狀態是個大物件、但畫面只在乎其中一個欄位時，用 `select` 避免無關欄位變動也觸發重建。

```dart
// 只有 keyword 變才重建，onlyPinned 改變不影響
final keyword = ref.watch(noticeFilterProvider.select((s) => s.keyword));
```

用在 UI 端（`ConsumerWidget` 的 `build`）效益最大。

---

## 4. family 參數

同一種資料、依 id 分別快取時用 `family`。

```dart
class NoticeDetailNotifier extends AsyncNotifier<Notice> {
  @override
  Future<Notice> build(String id) async {
    final service = ref.read(noticeApiServiceProvider);
    final result = await service.getNotice(id);

    return result.fold(
      onSuccess: (notice) => notice,
      onFailure: (message, code) => throw Exception(message),
    );
  }
}

final noticeDetailProvider = AsyncNotifierProvider.autoDispose
    .family<NoticeDetailNotifier, Notice, String>(NoticeDetailNotifier.new);
```

使用：`ref.watch(noticeDetailProvider('abc123'))`。

**務必配 `autoDispose`** —— 否則每個看過的 id 都會永久留在記憶體。

---

## 5. 表單／篩選狀態

同步的 UI 狀態用 `Notifier<StateClass>`。狀態類別必須 immutable 且有 `copyWith`
（寫法與 model 相同，見 `flutter-model`）。

```dart
class NoticeFilterState {
  final String keyword;
  final bool onlyPinned;

  const NoticeFilterState({this.keyword = '', this.onlyPinned = false});

  NoticeFilterState copyWith({String? keyword, bool? onlyPinned}) {
    return NoticeFilterState(
      keyword: keyword ?? this.keyword,
      onlyPinned: onlyPinned ?? this.onlyPinned,
    );
  }
}

class NoticeFilterNotifier extends Notifier<NoticeFilterState> {
  @override
  NoticeFilterState build() => const NoticeFilterState();

  void setKeyword(String value) => state = state.copyWith(keyword: value);

  void togglePinnedOnly() => state = state.copyWith(onlyPinned: !state.onlyPinned);

  void reset() => state = const NoticeFilterState();
}

final noticeFilterProvider =
    NotifierProvider<NoticeFilterNotifier, NoticeFilterState>(
  NoticeFilterNotifier.new,
);
```

**每次都要建立新物件**（`state = state.copyWith(...)`）——
直接改欄位不會觸發重建，因為參考沒變。

---

## 6. 手動刷新

`ref.invalidate` 讓 provider 丟棄目前狀態並重新執行 `build()`。

```dart
// 下拉刷新
RefreshIndicator(
  onRefresh: () async => ref.invalidate(noticeListProvider),
  child: ...,
)

// 送出表單後重取列表
await ref.read(noticeApiServiceProvider).createNotice(...);
ref.invalidate(noticeListProvider);
```

想在刷新期間**保留舊資料**（避免畫面閃回 loading），在 UI 端用
`when(skipLoadingOnRefresh: true, ...)`，而不是改 provider。

> **`invalidate` vs `refresh`：** 只是要它重取用 `invalidate`；
> 需要拿到重取後的結果才用 `await ref.refresh(xProvider.future)`。
