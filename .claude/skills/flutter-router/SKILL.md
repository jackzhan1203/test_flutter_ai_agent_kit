---
name: flutter-router
description: "go_router 路由與導航規範。Use when: 新增路由、頁面跳轉、導航、go_router、GoRoute、ShellRoute、StatefulShellRoute、底部導航列、Tab、redirect、登入守衛、傳遞參數、deep link。"
---

# 路由與導航（go_router）

路由檔位置與路由常數 class 名稱，見專案 `docs/architecture.md` 的命名對照表。

## 核心規則

1. 統一用 go_router，禁 `Navigator.pushNamed` / `MaterialApp.routes`。
2. 所有路徑字串集中在單一常數 class，**禁在頁面內硬編路徑字串**。
3. 路徑用 kebab-case；子頁用字串插值繼承父路徑，例如 `static const detail = '$notice/detail'`。
4. 每個 `GoRoute` 都要有 `name`（PascalCase），供 `goNamed` 與分析追蹤使用。
5. 導航用 `context.push(...)`（要能返回）／`context.go(...)`（取代整個堆疊，如登入後進主頁）。
6. 底部導航列**需要保留各 Tab 狀態** → `StatefulShellRoute.indexedStack`；**不需要保留** → `ShellRoute`。
7. 全螢幕頁面（不顯示底部導覽列）註冊在 shell **外層**。

## 完整範例

```dart
abstract final class AppRouter {
  static const home = '/';
  static const notice = '/notice';
  static const noticeDetail = '$notice/detail';
  static const login = '/login';
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRouter.home,
    redirect: (context, state) {
      final isLoggedIn = ref.read(authProvider).isLoggedIn;
      final goingToLogin = state.matchedLocation == AppRouter.login;

      if (!isLoggedIn && !goingToLogin) return AppRouter.login;
      if (isLoggedIn && goingToLogin) return AppRouter.home;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRouter.login,
        name: 'Login',
        builder: (_, __) => const LoginPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: AppRouter.home, name: 'Home', builder: (_, __) => const HomePage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: AppRouter.notice, name: 'Notice', builder: (_, __) => const NoticeListPage()),
          ]),
        ],
      ),
      GoRoute(
        path: AppRouter.noticeDetail,
        name: 'NoticeDetail',
        builder: (_, state) =>
            NoticeDetailPage(id: state.uri.queryParameters['id']!),
      ),
    ],
  );
});
```

範例中的 `authProvider` / `LoginPage` / `HomePage` / `MainShell` / `NoticeDetailPage` 僅為示意，
用來說明 redirect 與 shell 的接線方式，不是本規範提供的元件。

## 傳遞與接收參數

1. **少量識別碼**用 query 或 path 參數：`context.push('${AppRouter.noticeDetail}?id=$id')`，
   接收端 `state.uri.queryParameters['id']`。
2. **整個物件**用 `extra`：`context.push(path, extra: notice)`，接收端 `state.extra as Notice`。
   `extra` **不支援 deep link 與 App 重啟還原**，接收端仍須能靠 id 自己重取，否則從通知點進來會拿到 null。
3. **接收返回值**：`final ok = await context.push<bool>(path)`，回傳端 `context.pop(true)`。

## 禁止事項

1. 禁硬編路徑字串 —— 一律用常數。
2. 禁混用 `Navigator.push` 與 go_router。
3. 禁 `GoRoute` 缺 `name`。
4. 禁在 provider／service 內做導航 —— 導航是 UI 層的事。
5. 禁在 `redirect` 內做非同步呼叫 —— `redirect` 必須是同步的；
   需要非同步判斷就先在 provider 備好狀態，`redirect` 只讀結果。
