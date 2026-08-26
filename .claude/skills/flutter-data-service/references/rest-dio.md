# REST (dio) 資料層

`ApiClient` 已經把 `DioException` 統一映射成 `AppException`，
所以 service 只需要 `on AppException catch`，**不要**在 service 內再 catch `DioException`。

---

## 1. 後端回應慣例

多數後端採用外殼包裝：

```json
{ "state": true, "message": "成功", "result": { ... } }
```

HTTP 200 不代表業務成功 —— **一定要檢查 `state`**，`state != true` 時把後端的 `message`
原封不動回傳給使用者（後端訊息通常比前端兜底訊息精確）：

```dart
if (response.data['state'] != true) {
  return Failure(message: response.data['message'] as String? ?? '取得資料失敗');
}
```

後端若不是這種外殼（直接回陣列或物件），就跳過這段，直接解析 `response.data`。

---

## 2. CancelToken 傳遞

**每個方法都接受可選 `CancelToken?`**，原封不動轉交 `ApiClient`。
service 自己不建立 `CancelToken` —— 由 provider 建立並負責取消（見 `flutter-provider`）。

```dart
Future<Result<Notice>> getNotice(String id, {CancelToken? cancelToken}) async {
  final response = await _apiClient.get('/api/notices/$id', cancelToken: cancelToken);
  ...
}
```

取消時 `ApiClient` 會拋出 `AppException(type: AppErrorType.cancelled)`。
被取消是**正常流程不是錯誤**，provider 通常應該忽略它，不要顯示錯誤畫面。

---

## 3. Bearer token 攔截器

掛在 `apiClient.interceptors`，於 App 啟動注入 `ApiClient` 時一併掛上。

```dart
apiClient.interceptors.add(
  InterceptorsWrapper(
    onRequest: (options, handler) async {
      final token = await secureStorage.readAccessToken();
      if (token != null) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    },
  ),
);
```

---

## 4. 401 token refresh

多個請求可能同時收到 401。若每個都各自去刷新，會刷新 N 次並互相覆蓋。
必須用**刷新鎖 + 等待佇列**：

- `_isRefreshing` 旗標：已在刷新中就不再發起第二次。
- `_pendingRequests` 佇列：後到的請求先排隊，刷新成功後一起重試。
- **用另一個獨立的 dio instance 發刷新請求**，否則刷新請求自己也會被 401 攔截器攔到，造成無限遞迴。

```dart
onError: (e, handler) async {
  if (e.response?.statusCode != 401) return handler.next(e);

  if (_isRefreshing) {
    _pendingRequests.add(() => _retry(e.requestOptions, handler));
    return;
  }

  _isRefreshing = true;
  final ok = await _refreshToken();   // 用 _refreshDio，不是主 dio
  _isRefreshing = false;

  if (!ok) {
    _pendingRequests.clear();
    return handler.next(e);           // 交給上層導回登入頁
  }

  for (final retry in _pendingRequests) {
    retry();
  }
  _pendingRequests.clear();
  await _retry(e.requestOptions, handler);
}
```

刷新失敗時不要在攔截器裡導航 —— 讓 `AppException(type: unauthorized)` 往上拋，
由 App 層監聽登入狀態的 provider 統一處理。

---

## 5. 檔案上傳與二進位下載

上傳用 `FormData`：

```dart
/// 上傳公告附件。
Future<Result<String>> uploadAttachment(String filePath, {CancelToken? cancelToken}) async {
  try {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    final response = await _apiClient.post('/api/attachments', data: form, cancelToken: cancelToken);
    return Success(response.data['result']['url'] as String);
  } on AppException catch (e) {
    return Failure(message: e.message, code: e.code);
  } catch (e) {
    return Failure(message: '上傳附件失敗');
  }
}
```

下載二進位需要 `ResponseType.bytes`，在 `ApiClient` 加一個專用方法，
**不要**在 service 內直接碰 dio。

---

## 6. 常見錯誤

- ❌ 在 service 內 `catch (DioException)` —— `ApiClient` 已經轉好了，這樣會攔不到。
- ❌ 只看 HTTP 狀態碼不看 `state` —— 業務失敗會被當成成功。
- ❌ 在 service 內建立 `CancelToken` —— 取消的時機是 provider 才知道的事。
- ❌ 把 `response.data` 原封不動回傳 —— 上層會拿到 `Map`，型別安全全失。
