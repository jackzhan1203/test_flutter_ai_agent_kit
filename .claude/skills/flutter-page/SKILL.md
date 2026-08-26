---
name: flutter-page
description: "Flutter 頁面與 UI 撰寫規範。Use when: 建立頁面、畫面、UI、Widget、Scaffold、AsyncValue.when、loading 狀態、error 狀態、下拉刷新、拆分元件、顏色、間距、響應式版面。"
---

# 頁面與 UI

檔案位置、頁面 class 命名、子元件資料夾名稱，見專案 `docs/architecture.md` 的命名對照表。

## 核心規則

1. 頁面用 `ConsumerWidget`；只有需要 `initState` / `dispose` / `AnimationController` 時才用 `ConsumerStatefulWidget`。
2. 非同步資料一律走 `AsyncValue.when`，**三個狀態都要處理**：loading／error（含重試）／data。
3. 可重取的列表頁配 `RefreshIndicator`，`onRefresh` 呼叫 `ref.invalidate(...)`。
4. **顏色只能來自 `AppColors`** —— 禁 `Color(0xFF...)`、禁 `Colors.xxx`。
5. 間距用 `SizedBox(height/width: n)`，常用 8 / 16；不用 `Padding` 包空白來製造間距。
6. **拆分門檻：超過 3 層巢狀或 50 行的子樹 → 抽成獨立 Widget。**
7. 建立任何共用元件前，先確認專案內是否已有 —— 不重複造輪子。
8. 頁面只負責組裝與綁定狀態，**不含業務邏輯** —— 邏輯在 provider。

## 完整範例

```dart
class NoticeListPage extends ConsumerWidget {
  const NoticeListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final noticesAsync = ref.watch(noticeListProvider);

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(title: const Text('公告')),
      body: noticesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$error',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.invalidate(noticeListProvider),
                child: const Text('重試'),
              ),
            ],
          ),
        ),
        data: (notices) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(noticeListProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: notices.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => NoticeCard(notice: notices[i]),
          ),
        ),
      ),
    );
  }
}
```

`NoticeCard` 是抽出去的子元件 —— 依規則 6，卡片內容一旦超過 3 層巢狀就該獨立成檔。
專案若已有標準的 AppBar／loading／error 共用元件，優先使用既有的，不要另寫一份。

**在事件 callback 內呼叫 notifier 的方法**（如卡片上的置頂按鈕）用
`ref.read(noticeListProvider.notifier).togglePin(id)` —— 用 `read` 不用 `watch`：
callback 只是取一次來用，不需要訂閱變化。`ref.read(...)` 取值、`ref.read(....notifier)` 取方法。

## 禁止事項

1. 禁硬編色值（`Color(0xFF...)` / `Colors.xxx`）—— 一律走 `AppColors`。
2. 禁頁面直接呼叫 service 或 `ApiClient` —— 一律透過 provider。
3. 禁在 `build()` 內 `ref.read`。
4. 禁在 `build()` 內做非同步呼叫或啟動 Future。
5. 禁只處理 `data` 而漏掉 loading／error 分支。
6. 禁在頁面內寫資料轉換邏輯 —— 該在 model 或 provider。

## 更多情境

斷點、`LayoutBuilder` 與 `MediaQuery` 的選用、文字與版面溢出處理
—— 見 `references/responsive.md`。
