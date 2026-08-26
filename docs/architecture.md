# Test Flutter AI Agent Kit 專案架構（feature-first）

本專案以**功能**為第一層目錄，同一個 feature 的 model、service、provider、頁面全部收在 `lib/features/<feature>/` 之下；跨 feature 共用的東西提升到 `core/` 或 `shared/`。

---

## 分層與資料流

```
presentation/pages/       (UI，ConsumerWidget)
   │  ref.watch / ref.read
   ▼
presentation/providers/   (Riverpod Notifier / AsyncNotifier)
   │  透過 provider 注入
   ▼
data/services/            (資料層，回傳 Result<T>)
   │  建構子注入
   ▼
core/network/api_client.dart   (dio 封裝，拋出 AppException)

data/models/  ← 被上述各層共用，本身不依賴任何一層
```

**單向依賴，不得逆向：**

- Page 只能 `watch` / `read` provider。
- Provider 只能呼叫 service。
- Service 透過 `ApiClient` 打 API，並回傳 `Result<T>`。
- **Page 絕不直接碰 service、`ApiClient` 或 dio。**

---

## 目錄結構

```
lib/
├── main.dart                       # ProviderScope 根節點
├── config/
│   └── app_config.dart             # 環境設定（baseUrl、逾時、flavor）
├── core/                           # 全域基礎設施，不依賴任何 feature
│   ├── network/
│   │   └── api_client.dart         # 唯一的 dio 封裝
│   ├── result/
│   │   └── result.dart             # sealed class Result<T>
│   ├── exceptions/
│   │   └── exceptions.dart         # AppException / AppErrorType
│   ├── theme/
│   │   ├── app_colors.dart         # AppColors
│   │   └── app_theme.dart          # AppTheme
│   └── local_storage/
│       ├── secure_storage_service.dart
│       ├── hive/
│       └── sqlite/
├── shared/                         # 跨 feature 共用
│   ├── widgets/
│   ├── models/
│   └── providers/
├── router/
│   └── router.dart                 # AppRouter 路徑常數 + routerProvider
└── features/
    └── <feature>/
        ├── data/
        │   ├── models/
        │   │   └── <name>.dart
        │   └── services/
        │       └── <feature>_api_service.dart
        └── presentation/
            ├── providers/
            │   └── <name>_provider.dart
            ├── pages/
            │   └── <feature>_page.dart
            └── widgets/            # 該 feature 專用子元件
```

---

## 命名對照表

新增任何檔案前先查此表。**這是本專案唯一的命名依據**，各 skill 不重複規定。

| 項目 | 值 |
|---|---|
| Model 檔 | `lib/features/<feature>/data/models/<name>.dart` |
| 資料層檔 | `lib/features/<feature>/data/services/<feature>_api_service.dart` |
| Provider 檔 | `lib/features/<feature>/presentation/providers/<name>_provider.dart` |
| Provider 變數 | `<name>Provider` |
| 頁面檔 | `lib/features/<feature>/presentation/pages/<feature>_page.dart` |
| 頁面 class | `<Feature>Page` |
| 子元件資料夾 | `lib/features/<feature>/presentation/widgets/` |
| 路由常數 class | `AppRouter` |
| 路由常數命名 | kebab-case，子頁用 `'$parent/child'` 插值 |

補充：檔名一律 snake_case；類別 PascalCase；`<feature>` 在目錄名與檔名前綴使用**同一個**名稱。

---

## 層間禁止事項

**1. Page 直接呼叫 service**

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
// ✓ 對：provider 只改狀態，導航留在 Page
```

**3. Service 持有業務狀態**

```dart
// ✗ 錯
class NoticeApiService {
  List<Notice>? _cached;   // service 必須 stateless
}
```

**4. feature 之間直接 import**

```dart
// ✗ 錯
import 'package:test_flutter_ai_agent_kit/features/auth/data/models/auth_token.dart';
// ✓ 對：跨 feature 共用一律提升到 shared/ 或 core/
```

> **feature-first 專屬鐵則：** feature 之間**禁止**直接互相 import。
> 一旦有第二個 feature 需要某個 model / widget / provider，就把它移到 `shared/`；
> 屬於基礎設施性質的則移到 `core/`。`core/` 不得反向依賴任何 feature。

---

## 本地儲存分工

| 儲存 | 用途 | 進入點 |
|---|---|---|
| flutter_secure_storage | token 等機密資料 | `lib/core/local_storage/secure_storage_service.dart` |
| Hive | 一般結構化快取（設定、清單快取） | `lib/core/local_storage/hive/` |
| SQLite (sqflite) | 需查詢／大量／交易的資料 | `lib/core/local_storage/sqlite/` |

Hive box 與 DB 連線一律在 `main.dart` 初始化完成後，透過 `ProviderScope` 的 `overrides` 注入，**不在 service 內開啟**。
