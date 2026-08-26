---
name: flutter-data-service
description: "Flutter 資料層（Service）撰寫規範，回傳 Result<T>，適用 REST / Firebase / 本地儲存。Use when: 串接 API、建立 service、呼叫後端、讀寫 Firestore、讀寫本地資料、錯誤處理、Result 包裝、資料來源。"
---

# 資料層（Service）

檔案位置與命名見專案 `docs/architecture.md` 的命名對照表。

## 介面契約（與後端無關）

無論後端是 REST、Firebase 還是本地儲存，資料層對上層的介面**完全一致**。
上層（provider、頁面）不需要知道資料從哪來。

1. 每個方法回傳 `Future<Result<T>>`；持續性資料流回傳 `Stream<Result<T>>`。
2. 依賴一律**建構子注入** —— 不在 service 內自行建立 dio、Firestore instance 或 DB 連線。
3. 檔案底部宣告對應的 `Provider`。
4. 每個公開方法加繁體中文 doc comment，說明這個方法在做什麼**業務動作**。
5. catch 已知例外（`AppException`）→ 回 `Failure(message: e.message, code: e.code)`。
6. 兜底 `catch (e)` → 回 `Failure`，訊息是**這個操作的中文描述**（如「取得公告失敗」），不是 `e.toString()`。
7. 保持 **stateless** —— 不快取、不持有業務狀態、不記憶上一次結果。

## 完整範例

以下以 REST (dio) 示範。Firebase 與本地儲存的寫法不同，見 `references/`。

```dart
class NoticeApiService {
  final ApiClient _apiClient;

  NoticeApiService(this._apiClient);

  /// 取得公告列表。
  Future<Result<List<Notice>>> getNotices({CancelToken? cancelToken}) async {
    try {
      final response = await _apiClient.get(
        '/api/notices',
        cancelToken: cancelToken,
      );

      if (response.data['state'] != true) {
        return Failure(
          message: response.data['message'] as String? ?? '取得公告失敗',
        );
      }

      final list = (response.data['result'] as List? ?? [])
          .map((e) => Notice.fromJson(e as Map<String, dynamic>))
          .toList();

      return Success(list);
    } on AppException catch (e) {
      return Failure(message: e.message, code: e.code);
    } catch (e) {
      return Failure(message: '取得公告失敗');
    }
  }
}

final noticeApiServiceProvider = Provider<NoticeApiService>((ref) {
  return NoticeApiService(ref.read(apiClientProvider));
});
```

## 禁止事項

1. 禁 service 持有狀態 —— 欄位只能是注入的依賴。
2. 禁 service 觸碰 `BuildContext`、`Navigator` 或任何 Widget。
3. 禁把後端型別洩漏給上層 —— 回傳型別不得出現 `Response`、`DocumentSnapshot`、`QuerySnapshot`、`DioException`。
4. 禁在 service 內拋例外給 provider —— 一律轉成 `Failure`。
5. 禁把 `e.toString()`、stack trace 或 URL 放進 `Failure.message` —— 那是要顯示給使用者看的。
6. 禁在 service 內做 UI 格式化 —— 日期字串、金額格式屬於 UI 層。

## 依後端選 reference

先讀專案根目錄 `AGENTS.md` 宣告的後端類型，再讀對應的一份：

| 後端類型 | 讀哪份 |
|---|---|
| REST (dio) | `references/rest-dio.md` |
| Firebase | `references/firebase.md` |
| 純本地 | `references/local.md` |

專案同時有遠端與本地時（如離線快取），**兩份都讀**。
