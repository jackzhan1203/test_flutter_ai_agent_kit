---
name: flutter-feature-workflow
description: "在 Flutter 專案新增一個完整 feature 的標準流程與檢查點。Use when: 新增頁面、新增功能、新增模組、串接新 API、規劃 feature、寫 feature spec、實作需求、開發新畫面。依 model → 資料層 → provider → 頁面 → 路由 順序進行。"
---

# 新增 Feature 標準流程

本 skill 只規定**順序與檢查點**。各層的寫法一律見對應的 skill，此處不重複。

## Phase 0 — 先規劃再動工

**在寫任何程式碼之前，先完成本節並把結論列給使用者確認。**

1. **feature 名稱**（snake_case）—— 各層資料夾與檔名前綴一律用同一個名稱。
2. **後端類型** —— 讀專案根目錄 `AGENTS.md` 的宣告，決定 `flutter-data-service` 要讀哪份 reference。
3. **API／資料規格來源** —— 規格未定或後端未完成時，先寫 mock 資料，
   並在該處標註 `// TODO: 後端完成後移除 mock`。
4. **是否屬於底部導航** —— 決定路由註冊在 shell 內層或外層。
5. **是否需要本地儲存** —— 決定要不要額外一份本地 service。

**以上有任一項不確定就先問，不要猜。**

## Step 0 — 取得目錄與命名

讀專案 `docs/architecture.md` 的目錄樹與命名對照表，取得本專案各層的檔案位置與命名規則。
**本 skill 不規定路徑** —— 同一套流程在 layer-first 與 feature-first 專案都適用。

## Step 1–5 — 建立順序

| # | 要做什麼 | 寫法見 | 驗證點 |
|---|---|---|---|
| 1 | 定義資料模型 | `flutter-model` | 欄位與 API 回應欄位一一對應；日期欄位能正確 parse |
| 2 | 實作資料層 service | `flutter-data-service` | 每個方法回 `Result<T>`；成功與失敗路徑都有回傳 |
| 3 | 實作 provider | `flutter-provider` | `Result` 已用 `fold` 拆掉；provider 狀態型別不是 `Result` |
| 4 | 實作頁面與子元件 | `flutter-page` | loading／error／data 三個狀態都有畫面；顏色全來自 `AppColors` |
| 5 | 註冊路由 | `flutter-router` | 路徑常數已加入；入口處用常數跳轉，非硬編字串 |

依序進行，每一步的驗證點通過才做下一步。
Step 2 依賴 Step 1 的型別、Step 3 依賴 Step 2 的方法簽章 —— 跳著做會需要回頭改。

## 完成檢查

- [ ] `flutter analyze` 無新增 warning／error
- [ ] 各層命名符合 `docs/architecture.md` 的命名對照表
- [ ] UI 文字、錯誤訊息、註解皆為繁體中文
- [ ] 未使用任何 codegen 套件
- [ ] 只改動本次 feature 相關檔案（路由檔除外）
- [ ] 若有 mock 資料，已標註 `// TODO`
