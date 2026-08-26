# {{PROJECT_NAME}} 專案架構（layer-first）

本專案以**層**為第一層目錄，同一個 feature 的檔案依所屬層分散在 `models/`、`services/`、`providers/`、`views/` 之下，各層底下再開同名的 feature 子資料夾。

---

## 分層與資料流

```
views/          (UI，ConsumerWidget)
   │  ref.watch / ref.read
   ▼
providers/      (Riverpod Notifier / AsyncNotifier)
   │  透過 provider 注入
   ▼
services/       (資料層，回傳 Result<T>)
   │  建構子注入
   ▼
api/api_client.dart   (dio 封裝，拋出 AppException)

models/  ← 被上述各層共用，本身不依賴任何一層
```

**單向依賴，不得逆向：**

- View 只能 `watch` / `read` provider。
- Provider 只能呼叫 service。
- Service 透過 `ApiClient` 打 API，並回傳 `Result<T>`。
- **View 絕不直接碰 service、`ApiClient` 或 dio。**

---

## 目錄結構

```
lib/
├── main.dart                       # ProviderScope 根節點
├── api/
│   └── api_client.dart             # 唯一的 dio 封裝
├── config/
│   └── app_config.dart             # 環境設定（baseUrl、逾時、flavor）
├── models/
│   └── <feature>/                  # 手寫 model
├── services/
│   ├── <feature>/
│   │   └── <feature>_api_service.dart
│   └── local_storage/
│       ├── secure_storage_service.dart
│       ├── hive/
│       └── sqlite/
├── providers/
│   └── <feature>/
│       └── <name>_provider.dart    # 大型 feature 再分 notifier/ 與 state/
├── router/
│   └── router.dart                 # AppRouter 路徑常數 + routerProvider
├── utils/
│   ├── result.dart                 # sealed class Result<T>
│   ├── exceptions.dart             # AppException / AppErrorType
│   ├── app_colors.dart             # AppColors
│   └── app_theme.dart              # AppTheme
└── views/
    ├── <feature>/
    │   ├── <feature>_page.dart
    │   └── components/             # 該頁專用子元件（複數）
    └── share/                      # 跨頁共用元件
```

---

## 命名對照表

新增任何檔案前先查此表。**這是本專案唯一的命名依據**，各 skill 不重複規定。

| 項目 | 值 |
|---|---|
| Model 檔 | `lib/models/<feature>/<name>.dart` |
| 資料層檔 | `lib/services/<feature>/<feature>_api_service.dart` |
| Provider 檔 | `lib/providers/<feature>/<name>_provider.dart` |
| Provider 變數 | `<name>Provider` |
| 頁面檔 | `lib/views/<feature>/<feature>_page.dart` |
| 頁面 class | `<Feature>Page` |
| 子元件資料夾 | `lib/views/<feature>/components/`（複數） |
| 路由常數 class | `AppRouter` |
| 路由常數命名 | kebab-case，子頁用 `'$parent/child'` 插值 |

補充：檔名一律 snake_case；類別 PascalCase；`<feature>` 各層使用**同一個**名稱。

---

## 層間禁止事項

**1. View 直接呼叫 service**

```dart
// ✗ 錯
final result = await ref.read(noticeApiServiceProvider).getNotices();
// ✓ 對：透過 provider
final notices = ref.watch(noticeListProvider);
```

**2. Provider 內操作 BuildContext / 導航**

```dart
// ✗ 錯
if (state.hasError) Navigator.of(context).pop();
// ✓ 對：provider 只改狀態，導航留在 View
```

**3. Service 持有業務狀態**

```dart
// ✗ 錯
class NoticeApiService {
  List<Notice>? _cached;   // service 必須 stateless
}
```

**4. Model 依賴 UI 或網路**

```dart
// ✗ 錯
import 'package:flutter/material.dart';   // model 不得引入 Flutter
```

---

## 本地儲存分工

| 儲存 | 用途 | 進入點 |
|---|---|---|
| flutter_secure_storage | token 等機密資料 | `lib/services/local_storage/secure_storage_service.dart` |
| Hive | 一般結構化快取（設定、清單快取） | `lib/services/local_storage/hive/` |
| SQLite (sqflite) | 需查詢／大量／交易的資料 | `lib/services/local_storage/sqlite/` |

Hive box 與 DB 連線一律在 `main.dart` 初始化完成後，透過 `ProviderScope` 的 `overrides` 注入，**不在 service 內開啟**。
