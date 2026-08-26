# Firebase 資料層

Firebase 沒有 `ApiClient`，所以**例外映射要在 service 自己做**。
介面契約不變：一樣回 `Result<T>`，一樣不把 Firebase 型別洩漏給上層。

---

## 1. FirebaseException 映射

`FirebaseException.code` 是字串（不是 HTTP 狀態碼）。寫一個共用的映射函式：

```dart
AppException mapFirebaseError(FirebaseException e, String fallbackMessage) {
  return switch (e.code) {
    'permission-denied' =>
      const AppException(message: '沒有權限執行此操作', code: 'permission-denied', type: AppErrorType.forbidden),
    'unauthenticated' =>
      const AppException(message: '登入已過期，請重新登入', code: 'unauthenticated', type: AppErrorType.unauthorized),
    'not-found' =>
      const AppException(message: '找不到資料', code: 'not-found', type: AppErrorType.notFound),
    'unavailable' =>
      const AppException(message: '網路連線異常，請檢查網路狀態', code: 'unavailable', type: AppErrorType.network),
    'deadline-exceeded' =>
      const AppException(message: '連線逾時，請稍後再試', code: 'deadline-exceeded', type: AppErrorType.timeout),
    _ => AppException(message: fallbackMessage, code: e.code),
  };
}
```

訊息一律繁體中文，**不要**把 `e.message` 直接丟給使用者（Firebase 的原始訊息是英文技術描述）。

---

## 2. doc.id 併入 model

Firestore 的文件 id **不在 `data()` 裡**。model 的 `fromJson` 期待 `id` 欄位，
所以要在解析前把 id 補進 map：

```dart
Notice _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  return Notice.fromJson({...doc.data()!, 'id': doc.id});
}
```

寫回 Firestore 時則要**移除** `id`（id 是文件路徑的一部分，不該重複存在欄位裡）：

```dart
final data = notice.toJson()..remove('id');
await _firestore.collection('notices').doc(notice.id).set(data);
```

---

## 3. Timestamp 與 DateTime

Firestore 存的日期是 `Timestamp`，不是 ISO 8601 字串 ——
`DateTime.parse()` 會直接失敗。model 的 `fromJson` 需要分支處理：

```dart
DateTime _asDateTime(dynamic v) => switch (v) {
      Timestamp t => t.toDate(),
      String s => DateTime.parse(s),
      _ => throw FormatException('無法解析日期：$v'),
    };
```

這屬於 model 層的防禦解析，寫法見 `flutter-model` 的 `references/edge-cases.md` 第 6 節。
寫回時用 `Timestamp.fromDate(dateTime)`。

---

## 4. Stream<Result<T>>：即時訂閱

Firestore 的強項是即時更新。一次性查詢用 `Future<Result<T>>`，
需要畫面跟著資料庫變動就用 `Stream<Result<T>>`。

```dart
class NoticeFirestoreService {
  final FirebaseFirestore _firestore;

  NoticeFirestoreService(this._firestore);

  /// 訂閱公告列表，資料庫變動時自動推送新結果。
  Stream<Result<List<Notice>>> watchNotices() {
    return _firestore
        .collection('notices')
        .orderBy('publishedAt', descending: true)
        .snapshots()
        .map<Result<List<Notice>>>(
          (snap) => Success(snap.docs.map(_fromDoc).toList()),
        )
        .handleError((Object e) {
      if (e is FirebaseException) {
        final mapped = mapFirebaseError(e, '取得公告失敗');
        return Failure<List<Notice>>(message: mapped.message, code: mapped.code);
      }
      return const Failure<List<Notice>>(message: '取得公告失敗');
    });
  }

  /// 取得單筆公告（一次性）。
  Future<Result<Notice>> getNotice(String id) async {
    try {
      final doc = await _firestore.collection('notices').doc(id).get();
      if (!doc.exists) return const Failure(message: '找不到這則公告');
      return Success(_fromDoc(doc));
    } on FirebaseException catch (e) {
      final mapped = mapFirebaseError(e, '取得公告失敗');
      return Failure(message: mapped.message, code: mapped.code);
    } catch (e) {
      return const Failure(message: '取得公告失敗');
    }
  }
}

final noticeFirestoreServiceProvider = Provider<NoticeFirestoreService>((ref) {
  return NoticeFirestoreService(FirebaseFirestore.instance);
});
```

上層對應的 `StreamNotifier` 寫法見 `flutter-provider` 的 `references/patterns.md`。

---

## 5. 沒有 CancelToken

Firebase 沒有 `CancelToken` 這種東西：

- **串流**：訂閱本身可取消 —— provider 在 `ref.onDispose` 內取消 `StreamSubscription`。
- **一次性查詢**：無法取消。若擔心結果回來時頁面已關閉，在使用結果前檢查 provider 是否已 dispose。

所以 Firebase 專案的 service 方法**不接受 `CancelToken?` 參數**，簽章比 REST 版更短。

---

## 6. 離線快取

Firestore 預設啟用離線持久化，斷網時會回傳快取資料。需要明確控制時用 `Source`：

| 需求 | 寫法 |
|---|---|
| 一定要最新（如結帳前確認庫存） | `.get(const GetOptions(source: Source.server))` |
| 允許舊資料、要求秒開 | `.get(const GetOptions(source: Source.cache))` |
| 預設（有快取先給快取，同時抓新的） | `.get()` |

用 `Source.server` 時斷網會拋 `unavailable`，會被映射成 `AppErrorType.network` —— 這是預期行為。

---

## 7. 常見錯誤

- ❌ 回傳 `DocumentSnapshot` / `QuerySnapshot` 給 provider —— 違反介面契約。
- ❌ 忘記把 `doc.id` 併進 map —— model 的 `id` 欄位會 parse 失敗。
- ❌ 對 `Timestamp` 用 `DateTime.parse` —— 型別不符直接爆。
- ❌ 把 `e.message`（英文）直接顯示給使用者。
- ❌ 在 service 內訂閱 `snapshots()` 並自己存 `StreamSubscription` —— service 必須 stateless，訂閱歸 provider 管。
