---
description: 初始化一個新的 Flutter 專案：產生 AGENTS.md 與 docs/architecture.md，複製基礎設施檔，安裝套件。
---

# 初始化 Flutter 專案

在已 `flutter create` 好的專案根目錄執行。以下六步依序完成，每步都要跑驗證。

## 1. 問使用者兩個問題

**兩題都要問，不要猜。** 答案決定後面每一步。

- **架構取向**：`layer-first`（層在外、feature 在內）還是 `feature-first`（feature 在外、層在內）？
- **後端類型**：`REST (dio)`、`Firebase`、還是 `純本地`？（可複選，例如 REST + 純本地做離線快取）

順便從 `pubspec.yaml` 的 `name` 欄位讀出**實際套件名**，後面取代 import 會用到。

## 2. 產生 `docs/architecture.md`

把 `templates/architecture.<所選架構>.md` 複製到專案的 `docs/architecture.md`，
並把檔內 `{{PROJECT_NAME}}` 換成實際專案名稱。

**驗證**：`docs/architecture.md` 存在，且檔內已無 `{{` 字樣。

## 3. 產生 `AGENTS.md` 與 `CLAUDE.md`

由 `templates/AGENTS.md.tmpl` 產生專案根目錄的 `AGENTS.md`，替換四個佔位符：

| 佔位符 | 填什麼 |
|---|---|
| `{{PROJECT_NAME}}` | 專案顯示名稱 |
| `{{ONE_LINE_DESCRIPTION}}` | 一句話說明這個 App 做什麼（問使用者） |
| `{{BACKEND_TYPE}}` | 步驟 1 的答案 |
| `{{ARCHITECTURE}}` | 步驟 1 的答案 |
| `{{PACKAGE_NAME}}` | `pubspec.yaml` 的 `name` |

同時建立 `CLAUDE.md`，內容**只有一行**：`@AGENTS.md`。

**驗證**：`AGENTS.md` 內已無 `{{` 字樣；`CLAUDE.md` 只有一行。

## 4. 複製基礎設施檔

從 `templates/lib/` 複製，依後端類型決定要哪些：

| 檔案 | 何時複製 |
|---|---|
| `utils/result.dart` | 一律 |
| `utils/exceptions.dart` | 一律 |
| `utils/app_colors.dart` | 一律 |
| `utils/app_theme.dart` | 一律 |
| `api/api_client.dart` | 僅 `REST (dio)` |

複製後執行**兩項調整**：

1. 全域取代 `package:my_app/` → `package:<實際套件名>/`
2. 依 `docs/architecture.md` 的目錄樹調整**檔案落點與 import 路徑**。
   layer-first 的落點就是模板原本的 `utils/` 與 `api/`；
   feature-first 要移到 `core/result/`、`core/exceptions/`、`core/theme/`、`core/network/`，
   import 路徑跟著改。

**驗證**：`grep -rn "package:my_app/" lib/` 無結果。

## 5. 安裝套件

```
flutter pub add flutter_riverpod go_router
```

依後端類型追加：

| 後端 | 追加 |
|---|---|
| REST (dio) | `flutter pub add dio` |
| Firebase | `flutter pub add firebase_core cloud_firestore` |
| 純本地 | `flutter pub add hive_ce`（鍵值快取）或 `flutter pub add sqflite`（需查詢） |
| 存 token | `flutter pub add flutter_secure_storage` |

**不得安裝**：`freezed`、`freezed_annotation`、`json_serializable`、`json_annotation`、
`build_runner`、`riverpod_annotation`、`riverpod_generator`。
本規範全部手寫，裝了 codegen 只會讓兩套寫法並存。

**驗證**：`grep -E "freezed|json_serializable|build_runner|riverpod_generator" pubspec.yaml` 無結果。

## 6. 最終驗證

```
flutter analyze
```

必須輸出 `No issues found!`。有 error 先修完才算完成 —— 不要把壞掉的骨架留給後續開發。

接著在 `main.dart` 把 App 包上 `ProviderScope`，套用 `AppTheme.lightTheme` 與
`AppTheme.lockTextScale`；`REST (dio)` 專案還要在 `ProviderScope.overrides` 注入
`apiClientProvider`（模板預設會拋 `UnimplementedError` 提醒你）。

完成後即可用 `flutter-feature-workflow` skill 開始開發第一個 feature。
