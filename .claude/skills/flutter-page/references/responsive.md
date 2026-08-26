# 響應式與溢出處理

多數手機 App 不需要響應式版面。**先確認真的需要**（要上平板／桌面／橫向）再讀這份。
只是想解決「畫面爆掉」的問題，看第 3–5 節就好。

---

## 1. 斷點定義

集中成常數，不要在各頁面各寫一組數字。

```dart
abstract final class Breakpoints {
  static const double mobile = 600;
  static const double tablet = 1024;
}
```

| 寬度 | 裝置 | 典型版面 |
|---|---|---|
| < 600 | 手機 | 單欄，底部導航 |
| 600–1024 | 平板／折疊機展開 | 雙欄（列表＋詳情） |
| > 1024 | 桌面／橫向平板 | 側邊導航＋主內容 |

---

## 2. LayoutBuilder vs MediaQuery

| | 依據 | 用在 |
|---|---|---|
| `LayoutBuilder` | **父容器**給的約束 | 幾乎所有情況（推薦） |
| `MediaQuery` | **整個螢幕**尺寸 | 只在真的要知道螢幕本身時（如判斷是不是平板裝置） |

差別很重要：一個 Widget 放在側邊欄裡，`MediaQuery` 會回報整個螢幕很寬，
但它實際只有 300px 可用 —— 用 `MediaQuery` 就會做出爆版的版面。

```dart
LayoutBuilder(
  builder: (context, constraints) {
    if (constraints.maxWidth >= Breakpoints.mobile) {
      return const _TwoColumnLayout();
    }
    return const _SingleColumnLayout();
  },
)
```

---

## 3. 文字溢出

按「要不要保留完整內容」選：

```dart
// 截斷加省略號（最常用）
Text(title, maxLines: 2, overflow: TextOverflow.ellipsis)

// 縮小字體塞進去（標題、數字，不適合長文）
FittedBox(fit: BoxFit.scaleDown, child: Text(amount))

// 在 Row 裡讓文字吃掉剩餘空間（不加會直接溢出）
Row(children: [
  const Icon(Icons.person),
  const SizedBox(width: 8),
  Expanded(child: Text(name, overflow: TextOverflow.ellipsis)),
])
```

---

## 4. Row 溢出

`Row` 的子項是照自己想要的寬度擺的，加總超過就爆黃黑條紋。
**子項用 `Expanded` / `Flexible` 吃掉剩餘空間，不要給固定寬度。**

- `Expanded`：一定佔滿分配到的空間。
- `Flexible`：最多佔到分配到的空間，內容短就縮。
- 多個項目要按比例分配時用 `flex: 2` / `flex: 1`。

項目數量不固定、可能很多時改用 `Wrap`（自動換行）。

---

## 5. ListView 放進 Column

`Column` 給子項的高度約束是無界的，`ListView` 想要「所有可用高度」，
兩者相衝就會拋 render 例外。兩種解法：

```dart
// A. Expanded 包起來（推薦）：ListView 拿到明確高度，仍然是懶載入
Column(children: [
  const _Header(),
  Expanded(child: ListView(children: items)),
])

// B. shrinkWrap：ListView 縮成內容高度
Column(children: [
  const _Header(),
  ListView(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), children: items),
])
```

**優先用 A。** B 會一次建立所有子項（失去懶載入），資料量一大就卡；
只有在「筆數確定很少、且整個頁面要一起捲動」時才用 B —— 那種情況通常更該用
`CustomScrollView` + `SliverList`。

---

## 6. 鍵盤遮擋輸入框

```dart
Scaffold(
  resizeToAvoidBottomInset: true,   // 預設就是 true，別關掉
  body: SingleChildScrollView(
    padding: EdgeInsets.only(
      bottom: MediaQuery.of(context).viewInsets.bottom,
    ),
    child: const _Form(),
  ),
)
```

表單頁一律包 `SingleChildScrollView` —— 小螢幕加上鍵盤彈出，版面幾乎一定不夠高。

---

## 7. 除錯技巧

- 版面爆掉但看不出是誰：在 `main()` 加 `debugPaintSizeEnabled = true`（來自
  `package:flutter/rendering.dart`），會畫出所有 Widget 的邊界。
- 想確認某個 Widget 實際拿到多大：暫時包一層 `ColoredBox` 看範圍。
- 錯誤訊息對照：
  - `RenderFlex overflowed by N pixels` → 第 3–4 節
  - `Vertical viewport was given unbounded height` → 第 5 節
  - `BoxConstraints forces an infinite width` → 在 flex 容器交叉軸傳了 `double.infinity`
