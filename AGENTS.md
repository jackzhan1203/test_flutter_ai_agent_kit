# Test Flutter AI Agent Kit

<!-- 一句話說明這個 App 在做什麼、給誰用。例：派遣員工 App（打卡、排班、薪資、通知）。 -->
Flutter AI Agent Kit 測試 App —— 用來驗證 Flutter AI agent 工具組與本專案開發規範的示範專案。

## 技術棧

Flutter + Riverpod 3（手寫 provider）+ go_router + REST (dio)。

**不使用任何 codegen** —— 無 freezed、json_serializable、build_runner、riverpod_generator。
Model 全部手寫（`final` 欄位 + `fromJson` / `toJson` / `copyWith`）。

## 後端類型

**REST (dio)**（REST (dio) / Firebase / 純本地）

> 此宣告決定 `flutter-data-service` skill 要讀哪一份 reference。
> 專案同時有遠端與本地時，在此一併列出。

## 架構

**feature-first**（layer-first / feature-first）

分層、目錄結構與命名對照表見 [docs/architecture.md](docs/architecture.md)。
**新增檔案前先查該文件的命名對照表** —— 那是本專案唯一的命名依據。

## 驗證方式

- `flutter analyze` —— 無新增 warning／error
- UI 變更以手動執行 App 確認

## 專案硬規則

1. UI 文字、註解、doc comment、錯誤訊息一律**繁體中文**。
2. import 用 package 絕對路徑：`package:test_flutter_ai_agent_kit/...`，不用相對路徑。
3. 顏色只能取自 `AppColors` —— 禁 `Color(0xFF...)`、禁 `Colors.xxx`。
4. 資料層一律回傳 `Result<T>`，不把例外或後端型別拋給上層。
5. **不主動 `git commit`** —— 即使 skill 或流程文件明文要求 commit（例如 `superpowers:brainstorming`
   的「寫完 spec 後 commit」），也一律先問過使用者才執行。何時進版控由使用者決定。

---

<!--
CLAUDE.md 只需寫一行：@AGENTS.md
AI 行為準則（要不要先問、改動範圍多大等）請自行寫在 CLAUDE.md，不要放進本檔。
本檔只記載「這個專案的事實」。
-->
