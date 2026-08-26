# 本地儲存資料層

**介面契約與 REST 完全相同** —— 一樣回 `Result<T>`。
所以上層的 provider 與頁面寫法**不需要任何改變**，
純本地 App 與有後端的 App 在 provider 層以上長得一模一樣。

---

## 1. 三種儲存的分工

| 儲存 | 用途 | 不要拿來做 |
|---|---|---|
| `flutter_secure_storage` | token、密碼、憑證等機密 | 大量資料（它慢，且有大小限制） |
| Hive | 一般結構化快取：設定、清單快取、草稿 | 需要複雜查詢或關聯的資料 |
| SQLite (`sqflite`) | 需查詢／排序／交易／大量筆數的資料 | 單純的鍵值設定（殺雞用牛刀） |

選擇原則：**要不要下條件查？** 要 → SQLite；不要 → Hive。**是不是機密？** 是 → secure storage。

---

## 2. 初始化在外面做，不在 service 內

Box 與 DB 連線的開啟是**非同步且只該做一次**的事。
一律在 `main.dart` 初始化完成後，透過 `ProviderScope` 的 `overrides` 注入已開好的實例。

```dart
// main.dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  final noticeBox = await Hive.openBox<Map>('notices');

  runApp(
    ProviderScope(
      overrides: [noticeBoxProvider.overrideWithValue(noticeBox)],
      child: const MyApp(),
    ),
  );
}

final noticeBoxProvider = Provider<Box<Map>>((ref) {
  throw UnimplementedError('請在 main.dart 的 ProviderScope overrides 注入 noticeBoxProvider');
});
```

**禁止**在 service 的方法內 `await Hive.openBox(...)` —— 那會讓每次呼叫都付初始化成本，
而且 service 就不再 stateless。

---

## 3. Hive service 範例

```dart
class NoticeCacheService {
  final Box<Map> _box;

  NoticeCacheService(this._box);

  /// 讀取已快取的公告列表。
  Future<Result<List<Notice>>> getCachedNotices() async {
    try {
      final list = _box.values
          .map((e) => Notice.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return Success(list);
    } catch (e) {
      return const Failure(message: '讀取公告快取失敗');
    }
  }

  /// 覆寫公告快取。
  Future<Result<void>> saveNotices(List<Notice> notices) async {
    try {
      await _box.clear();
      await _box.putAll({for (final n in notices) n.id: n.toJson()});
      return const Success(null);
    } catch (e) {
      return const Failure(message: '儲存公告快取失敗');
    }
  }
}

final noticeCacheServiceProvider = Provider<NoticeCacheService>((ref) {
  return NoticeCacheService(ref.read(noticeBoxProvider));
});
```

Hive 取回的是 `Map` 而非 `Map<String, dynamic>`，**一定要 `Map<String, dynamic>.from(e)`**，
否則 model 的 `fromJson` 會型別不符。

---

## 4. SQLite service 範例

```dart
class NoticeDbService {
  final Database _db;

  NoticeDbService(this._db);

  static const createTableSql = '''
    CREATE TABLE IF NOT EXISTS notices (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      content TEXT NOT NULL,
      published_at TEXT NOT NULL,
      is_pinned INTEGER NOT NULL DEFAULT 0
    )
  ''';

  /// 查詢公告，置頂優先、其次依發布時間新到舊。
  Future<Result<List<Notice>>> queryNotices({String? keyword}) async {
    try {
      final rows = await _db.query(
        'notices',
        where: keyword == null ? null : 'title LIKE ?',
        whereArgs: keyword == null ? null : ['%$keyword%'],
        orderBy: 'is_pinned DESC, published_at DESC',
      );
      return Success(rows.map(_fromRow).toList());
    } catch (e) {
      return const Failure(message: '查詢公告失敗');
    }
  }

  /// 批次覆寫公告（單一交易，全成功或全不動）。
  Future<Result<void>> replaceAll(List<Notice> notices) async {
    try {
      await _db.transaction((txn) async {
        await txn.delete('notices');
        for (final n in notices) {
          await txn.insert('notices', _toRow(n));
        }
      });
      return const Success(null);
    } catch (e) {
      return const Failure(message: '更新公告失敗');
    }
  }
}
```

SQLite 沒有 `bool` 型別，用 `INTEGER` 0/1；日期存 ISO 8601 字串（`TEXT`）以便排序。
資料表欄位用 snake_case，`_fromRow` / `_toRow` 負責與 model 的 camelCase 互轉。

---

## 5. 例外映射

本地儲存沒有統一的例外型別（Hive 與 sqflite 各拋各的）。
直接用兜底 `catch (e)` 回 `Failure`，訊息是操作的中文描述：

```dart
} catch (e) {
  return const Failure(message: '讀取公告快取失敗');
}
```

需要區分錯誤種類時（例如磁碟已滿 vs 資料損毀），才包成
`AppException(message: '...', type: AppErrorType.unknown)` 再處理。多數情況不需要。

---

## 6. 遠端 + 本地並存的策略該放哪

**不要放在 provider。** 快取優先 / 網路優先是資料層的決策，
應該另外做一個組合用的 service，注入遠端與本地兩個 service：

```dart
class NoticeRepository {
  final NoticeApiService _api;
  final NoticeCacheService _cache;

  NoticeRepository(this._api, this._cache);

  /// 取得公告：先回快取讓畫面秒開，成功打到 API 後再更新快取。
  Future<Result<List<Notice>>> getNotices({CancelToken? cancelToken}) async {
    final remote = await _api.getNotices(cancelToken: cancelToken);

    return remote.fold(
      onSuccess: (notices) async {
        await _cache.saveNotices(notices);
        return Success(notices);
      },
      onFailure: (message, code) async {
        // 網路失敗時退回快取；快取也空的才回報失敗
        final cached = await _cache.getCachedNotices();
        final list = cached.dataOrNull;
        if (list != null && list.isNotEmpty) return Success(list);
        return Failure<List<Notice>>(message: message, code: code);
      },
    );
  }
}
```

> 注意上面的 `fold` 兩個分支都回傳 `Future`，所以整體是 `Future<Result<...>>`，
> 呼叫端要 `await`。這樣 provider 就完全不知道有快取這件事 —— 它只看到 `Result`。

---

## 7. 常見錯誤

- ❌ 在 service 方法內 `openBox` / `openDatabase` —— 初始化成本與狀態都不該在這層。
- ❌ Hive 取回的 `Map` 沒轉成 `Map<String, dynamic>` 就丟給 `fromJson`。
- ❌ 把快取策略寫在 provider —— provider 會變成半個資料層。
- ❌ 本地 service 回傳裸 `List<Notice>` 而非 `Result<List<Notice>>` —— 破壞介面契約，上層就得為本地寫另一套。
