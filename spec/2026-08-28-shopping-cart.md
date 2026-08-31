# 購物車 — 功能規格

## 目標

在既有的商品瀏覽功能上加入購物車：使用者可把商品加入購物車、調整數量、勾選要結帳的項目、輸入優惠券代碼，並看到小計、優惠券折抵、運費、運費折抵與總計的完整明細，最後送出一筆訂單。

購物車內容**只存在記憶體**，App 重啟即清空。不使用 Hive、SQLite 或任何本地儲存。

## 範圍

**本次要做**

- 購物車頁：項目列表、數量控制、勾選部分結帳、刪除、清空、空車狀態
- 優惠券：輸入券碼套用（固定金額折抵／百分比折扣），一次一張
- 運費：固定運費 + 滿額免運
- 金額計算：小計、優惠券折抵、運費、運費折抵、總計
- 訂單確認頁：唯讀明細 + 確認下單
- 商品頁的購物車入口（AppBar 徽章件數、加入購物車、立即購買）

**本次不做**

- 本地儲存 / 跨啟動保留購物車
- 優惠券過期（`Coupon` 不含到期日）
- 免運券、指定分類券、指定商品券
- 多張優惠券疊加
- 真實結帳、金流、訂單查詢、訂單歷史
- 收藏 / 客服（維持現有的 SnackBar）
- 數量以鍵盤直接輸入（只有 ⊖ / ⊕）
- 重新向 API 校驗庫存或價格（加入購物車時取快照）

---

## 架構決策

### 跨 feature 依賴的方向

專案硬規則禁止 `features/` 之間互相 import，而購物車與商品是雙向需求：

| 誰要誰 | 用在哪 |
|---|---|
| product → cart | 詳情頁「加入購物車」「立即購買」、列表頁 AppBar 徽章件數 |
| cart → product | 購物車列要顯示商品標題、縮圖、單價、庫存上限 |
| cart → product | `formatTwdPrice()` 目前住在 `product_price.dart` |
| cart → product | `ProductImage` 目前住在 `features/product/presentation/widgets/` |

**決策：購物車的狀態與 model 提升到 `shared/`，畫面留在 `features/cart/`。**

`CartItem` 存**商品快照**（`productId` / `title` / `thumbnail` / `unitPrice` / `originalPrice` / `stockLimit`）而不是整個 `Product`，因此：

- `cart` 不依賴 `product` feature
- `Product` 及其子 model 不需要搬家
- 購物車不必為了 6 個欄位扛著整包 `reviews` 陣列

`Product` → `CartItem` 的轉換由 product 這一側提供 extension，依賴方向是 product → shared，合規。

被考慮但否決的方案：

- **`Product` 整包提升到 `shared/models/`** —— 要改 20 多支檔案與測試的 import，且違反 YAGNI。
- **cart 完全自包含，product 頁面直接 import cart provider** —— 直接違反專案硬規則。

### 檔案佈局

```
shared/
├── models/
│   ├── cart_item.dart          購物車一列（商品快照 + 數量 + 勾選）
│   ├── cart_state.dart         購物車狀態（items + appliedCoupon）
│   ├── cart_summary.dart       計算結果 + CouponIssue
│   ├── coupon.dart             Coupon + CouponType
│   ├── money.dart              roundToCents（純 Dart，不 import material）
│   └── shipping_policy.dart    運費政策
├── providers/
│   └── cart_provider.dart      CartNotifier + cartSummaryProvider + cartItemCountProvider
└── widgets/
    ├── price_text.dart         formatTwdPrice（從 product_price.dart 搬來）
    └── product_image.dart      商品圖（從 features/product 搬來，內容不改）

features/cart/
├── data/services/
│   └── coupon_local_service.dart
└── presentation/
    ├── providers/
    │   └── coupon_apply_provider.dart   券碼驗證的協調層（見下）
    ├── pages/
    │   ├── cart_page.dart
    │   └── order_confirm_page.dart
    └── widgets/
        ├── cart_line_tile.dart
        ├── quantity_stepper.dart
        ├── coupon_field.dart
        ├── cart_summary_panel.dart
        ├── cart_checkout_bar.dart
        └── cart_empty_view.dart

features/product/
└── data/models/product_cart_x.dart   新增：Product.toCartItem() extension
```

`formatTwdPrice` 放 `shared/widgets/price_text.dart` 而非新開 `shared/utils/` —— 它只服務顯示層，與 widget 同一個關注點，這樣不必改動 `docs/architecture.md` 的目錄定義。`product_price.dart` 改為 import 它，函式本身不改行為。

`ProductImage` 一併提升到 `shared/widgets/`：購物車每一列都要顯示縮圖，而該元件只依賴 `AppColors` 與一個 URL 字串、完全不碰 `Product`，搬家後 `features/product` 只需改三處 import（`product_grid_card.dart`、`product_list_tile.dart`、`product_image_carousel.dart`）。**不在 cart 複製一份 `Image.network`** —— 那會讓 loading／error 的處理分裂成兩份。這正是專案規則「一旦有第二個 feature 需要就提升到 `shared/`」的標準情形。

### 序列化的例外

專案的 flutter-model 規範要求 model 具備 `fromJson` / `toJson`。購物車是純記憶體，因此：

| Model | `fromJson` / `toJson` | 理由 |
|---|---|---|
| `CartItem` | **不寫** | 無序列化需求，寫了就是死碼 |
| `CartState` | **不寫** | 同上 |
| `CartSummary` | **不寫** | 純計算結果，不跨邊界 |
| `ShippingPolicy` | **不寫** | 常數政策 |
| `Coupon` | **要寫** | 資料層產出物；假券清單日後換 API 會用到 |

`copyWith` 同樣按需要決定：`CartItem`（改數量、改勾選）與 `CartState`（換清單、清券）必須有；`Coupon` 與 `ShippingPolicy` 有（規範預設）；**`CartSummary` 不寫** —— 它是計算結果，「只改其中一個欄位」沒有語意，寫了就是死碼。

這種「按需要決定」的判斷有既有先例：`ProductQuery` 就刻意不寫 `fromJson` / `toJson`，其註解寫明「專案禁的是 codegen，不是要求每個 class 都序列化」。

---

## 資料模型

### `CartItem`

```dart
final int productId;         // 識別與累加的依據
final String title;
final String thumbnail;
final double unitPrice;      // 加入當下的 discountedPrice，已 round 到分
final double originalPrice;   // 加入當下的 price，已 round 到分
final int stockLimit;        // 加入當下的 stock
final int quantity;
final bool selected;
```

衍生：

| Getter | 定義 |
|---|---|
| `lineTotal` | `roundToCents(unitPrice * quantity)` |
| `maxQuantity` | `min(stockLimit, 99)` |
| `hasDiscount` | `originalPrice > unitPrice` |

`lineTotal` 要再 round 一次：`unitPrice` 雖然已是分為單位，但 `8.94 * 3` 這類乘法在 IEEE754 下仍可能落在 `26.819999999999997`。不 round 的話測試沒辦法用 `expect(x, 26.82)` 這種精確斷言，畫面也可能出現差一分錢。同理 `subtotal` 在加總後也 round 一次。

全部欄位都是 `required`，**建構子不給預設值** —— flutter-model 規範要求非 null 欄位一律 `required`。「剛加入的商品是勾選狀態」這個語意由 `toCartItem()` 傳 `selected: true` 表達，不藏在建構子預設值裡。

`==` / `hashCode` **不寫**。專案只有 `ProductQuery` 有，且原因是它當 family key；購物車 model 沒有這個需求，測試改為逐一斷言欄位。

### `Product.toCartItem()`

```dart
extension ProductCartX on Product {
  CartItem toCartItem() => CartItem(
        productId: id,
        title: title,
        thumbnail: thumbnail,
        unitPrice: roundToCents(discountedPrice),
        originalPrice: roundToCents(price),
        stockLimit: stock,
        quantity: 1,
        selected: true,
      );
}
```

### `Coupon`

```dart
enum CouponType { fixedAmount, percentage }

final String code;          // 一律大寫儲存
final String label;         // 顯示用繁中說明
final CouponType type;
final double value;         // fixedAmount → 折抵金額；percentage → 15 表示折 15%
final double minSpend;      // 使用門檻（折抵前小計），0 = 無門檻
final double? maxDiscount;  // 僅 percentage 使用，null = 無上限
```

`fromJson` 的 `type` 以字串對應（`'fixedAmount'` / `'percentage'`），比照 `Product` 的 `availabilityStatus`：**未知值不得拋例外**，一律落到 `fixedAmount` 並讓 `value` 生效（最保守的解讀）。

`Coupon` 放在 `shared/models/` 而非 `features/cart/data/models/`，因為 `cart_provider` 住在 `shared/`、其 state 要持有 `appliedCoupon`，而 `shared/` 不得反向依賴 feature。

### `ShippingPolicy`

```dart
final double fee;            // 運費
final double freeThreshold;  // 免運門檻

static const ShippingPolicy standard =
    ShippingPolicy(fee: 60, freeThreshold: 1000);
```

做成 model 而非裸常數，是為了讓計算測試能注入不同政策，不必綁死 60 / 1000。

### `CartState`

```dart
final List<CartItem> items;
final Coupon? appliedCoupon;

CartState copyWith({
  List<CartItem>? items,
  Coupon? appliedCoupon,
  bool clearCoupon = false,   // 清空語意
});
```

初始值：`items` 為空 list、`appliedCoupon` 為 `null`。

`copyWith` 需要 `clearCoupon` 旗標 —— `removeCoupon()`、`clear()`、`removeSelected()` 都要把 `appliedCoupon` 設回 `null`，而 `?? this.appliedCoupon` 的寫法會把傳入的 `null` 當成「不修改」。這是 flutter-model 規範第 4 節「清空欄位語意」的標準作法，只有這一個欄位需要，其他欄位不加。

### `CartSummary`

```dart
final int selectedQuantity;      // 勾選項目的總件數（Σ quantity）
final double subtotal;
final double couponDiscount;
final double shippingFee;
final double shippingDiscount;
final double total;
final CouponIssue? couponIssue;  // 券已套用但當下不生效的原因

enum CouponIssue { belowMinSpend, noSelectedItems }
```

---

## 計算規則

計算是**純函式** `CartSummary.from({items, coupon, policy})`，不碰 provider、不碰 `BuildContext`，輸入輸出都是值。

### 順序

```
① 過濾    只取 selected == true 的項目
② 小計    subtotal = Σ (unitPrice × quantity)
③ 券折抵  couponDiscount
            coupon == null                  → 0，couponIssue = null
            subtotal == 0                   → 0，couponIssue = noSelectedItems
            subtotal < coupon.minSpend      → 0，couponIssue = belowMinSpend
            fixedAmount → min(value, subtotal)
            percentage  → min(subtotal × value / 100, maxDiscount ?? 無上限, subtotal)
④ 運費    subtotal == 0                    → shippingFee = 0, shippingDiscount = 0
          subtotal >= policy.freeThreshold → shippingFee = fee, shippingDiscount = fee
          否則                              → shippingFee = fee, shippingDiscount = 0
⑤ 總計    total = subtotal − couponDiscount + shippingFee − shippingDiscount
```

**免運門檻看 ② 的 `subtotal`，也就是優惠券折抵「前」的小計。** 券與運費因此完全解耦，兩條規則可各自單獨測試；使用者也不會遇到「套了券反而失去免運、只省到幾十元」的情況。

`couponDiscount` 恆 ≤ `subtotal`、`shippingDiscount` 恆 ≤ `shippingFee`，所以 `total` 不可能為負 —— 這是結構保證，不靠 clamp 補救。

### 優惠券套用後才失效

使用者套用 `SAVE100`（滿 1,000）後取消勾選商品，小計掉到 940。此時**保留券、折抵算 0、在明細列標示原因**，不自動移除券：

```
小計（勾選 2 件）        NT$940.00
優惠券 SAVE100            NT$0.00
  ✗ 未達 NT$1,000 門檻，還需 NT$60.00
運費                      NT$60.00
────────────────────────────────
總計                   NT$1,000.00
```

把商品勾回來，券自動恢復生效，不必重新輸入券碼。

### 小數處理

金額在**取快照時**就 round 到分（兩位小數），之後所有運算都建立在可顯示的精確值上。百分比券的折抵金額同樣 round。

這樣畫面上「各列金額相加 = 小計」永遠成立。若全程保留 `double` 精度、只在顯示時取兩位，使用者拿計算機加會發現差一分錢（`8.9427 × 3 = 26.83`，但顯示的 `8.94 × 3 = 26.82`）。

round 的輔助函式必須防非有限數：

```dart
double roundToCents(double v) => v.isFinite ? (v * 100).round() / 100 : 0;
```

`(double.nan * 100).round()` 會拋 `UnsupportedError`。雖然 `Product.fromJson` 走 `(json['price'] as num).toDouble()`、JSON 不可能給 NaN，但計算層是純函式、會被單元測試直接餵值。

放在 `shared/models/money.dart`，不跟 `formatTwdPrice` 一起住在 `shared/widgets/price_text.dart`：`roundToCents` 的使用者是 `product_cart_x.dart` 與 `cart_summary.dart`，兩者都在 model 層 —— 讓 model 層去 import `shared/widgets/` 底下的檔案方向很怪。分開之後 model 層完全不需要碰 `shared/widgets/`。

兩者的分工也剛好對應規範：`roundToCents` 是**數值換算（業務規則）**，`formatTwdPrice` 是**顯示格式（UI 層）** —— 與 `Product.discountedPrice` 既有註解「這是價格的換算結果（業務規則），不是顯示格式」同一個判準。

### 邊界

| 情境 | 預期結果 |
|---|---|
| 空車 | 全部 0，總計 `NT$0.00` |
| 有商品但全部取消勾選 | 小計 0、券折抵 0（`noSelectedItems`）、**運費 0**、總計 0 |
| 小計恰好 = 免運門檻 1,000 | 免運（`>=`，不是 `>`） |
| 小計恰好 = 券門檻 | 券生效（`>=`，不是 `>`） |
| 固定券 100、小計只有 50 | 折抵 50（不是 100）；運費照收 60；總計 60 |
| 百分比券 15%、上限 300、小計 5,000 | 折抵 300（不是 750） |
| 百分比券無上限（`maxDiscount == null`） | 不設限，只受 `subtotal` 限制 |
| 未套用券 | `couponDiscount = 0`、`couponIssue = null` |

---

## 狀態管理

```dart
final cartProvider =
    NotifierProvider<CartNotifier, CartState>(CartNotifier.new);
```

**不加 `.autoDispose`。** 專案其他 provider（如 `productQueryProvider`）都是 autoDispose，但購物車必須跨頁存活 —— 離開購物車頁回商品列表，車上的東西不能消失。

衍生 provider：

```dart
final cartSummaryProvider = Provider<CartSummary>((ref) {
  final cart = ref.watch(cartProvider);
  return CartSummary.from(items: cart.items, coupon: cart.appliedCoupon);
});

final cartItemCountProvider = Provider<int>((ref) => ...);
```

`CartSummary.from` 的 `policy` 參數預設為 `ShippingPolicy.standard`，所以 provider 不必傳。要驗證別的運費政策時**直接測 `CartSummary.from` 並傳入 policy**，不要為此加一個 policy provider —— App 沒有切換政策的需求。

`cartItemCountProvider` 是**所有項目**的 `Σ quantity`（不看勾選），因為 AppBar 徽章代表「車上有幾件」，與結帳勾選無關。

### `CartNotifier` 的動作

| 方法 | 行為 |
|---|---|
| `bool add(CartItem item)` | 同 `productId` 已存在則累加數量；累加後不得超過 `maxQuantity`。`stockLimit <= 0` 或已達 `maxQuantity` 時**不改變狀態並回傳 `false`**，讓 UI 提示 |
| `void setQuantity(int productId, int quantity)` | clamp 到 `1..maxQuantity`；找不到 id 時不動作 |
| `void increase(int productId)` | 達 `maxQuantity` 時不動作 |
| `void decrease(int productId)` | `quantity == 1` 時**不動作** —— 移除由 UI 確認後呼叫 `remove` |
| `void remove(int productId)` | |
| `void clear()` | 同時清掉 `appliedCoupon` |
| `void removeSelected()` | 移除所有勾選項目並清掉券（確認下單後呼叫） |
| `void toggleSelected(int productId)` | |
| `void setAllSelected(bool value)` | |
| `void applyCoupon(Coupon coupon)` | 只存券，**不驗證門檻** |
| `void removeCoupon()` | |

### 優惠券驗證的分層

刻意切成兩層，因為知識範圍不同：

- **`CouponLocalService.findByCode(String code)` → `Result<Coupon>`**
  只知道「有沒有這個券碼」。比對前先 `trim().toUpperCase()`。查不到回 `Failure(message: '無此優惠券代碼')`。假券清單是 service 內的常數，日後換成 REST 只改這一支。

  **`Failure` 的簽章是 `Failure({required String message, String? code})`，不包 `AppException`。** service 的職責是把例外轉成可直接顯示的繁中訊息（見 `ProductApiService` 的 `on AppException catch (e) => Failure(message: e.message, code: e.code)`）。本 service 沒有外部依賴、不會拋 `AppException`，所以只有「找到」與「找不到」兩條路徑。
- **`CartSummary.from(...)`**
  只有它知道小計，所以門檻判斷在這裡。

因此**套用只有一條路徑**：券碼存在就套用成功，門檻不滿足時由明細列顯示還差多少。不會出現「套用時可用、調整勾選後不可用」的雙重規則。

### 協調層：`couponApplyProvider`

套用券碼需要「呼叫 service → 成功則寫進購物車狀態 → 失敗則顯示訊息」。這條流程不能放在頁面（Page 禁止直接碰 service），也不能放在 `CartNotifier`（它住在 `shared/`，不得反向 import `features/cart/` 的 service）。

因此在 `features/cart/presentation/providers/coupon_apply_provider.dart` 放一個薄協調層：

```dart
/// 券碼驗證的錯誤訊息；`null` 代表沒有錯誤。
class CouponApplyNotifier extends Notifier<String?> {
  Future<void> apply(String code) async { ... }   // 成功 → 呼叫 cartProvider.notifier.applyCoupon
  void clearError();
}

final couponApplyProvider =
    NotifierProvider.autoDispose<CouponApplyNotifier, String?>(...);
```

依賴方向全部正確：`features/cart` → `shared`、`features/cart` → `features/cart`。錯誤訊息顯示在券碼輸入框下方（表單驗證的錯誤屬於欄位，不該用 SnackBar）。

移除券不需要經過這一層 —— 頁面直接呼叫 `cartProvider.notifier.removeCoupon()`。

### 假券清單

| 券碼 | 型別 | value | minSpend | maxDiscount | label |
|---|---|---|---|---|---|
| `SAVE50` | fixedAmount | 50 | 0 | — | 全站折 NT$50 |
| `SAVE100` | fixedAmount | 100 | 1000 | — | 滿 NT$1,000 折 NT$100 |
| `BIGSPEND` | fixedAmount | 500 | 5000 | — | 滿 NT$5,000 折 NT$500 |
| `PCT10` | percentage | 10 | 0 | null | 全站 9 折 |
| `PCT15` | percentage | 15 | 500 | 300 | 滿 NT$500 打 85 折（最高折 NT$300） |

這五張刻意涵蓋所有計算分支：無門檻／有門檻／高門檻（驗證未達門檻路徑）／百分比無上限／百分比有上限。

---

## 畫面一：購物車

路徑 `/cart`。

```
┌─ 購物車                          清空 ─┐
│ ☑ [圖] 商品標題最多兩行…              │
│      NT$8.94  ~~NT$9.99~~      🗑    │
│                       ⊖  3  ⊕        │
│ ─────────────────────────────────── │
│ ☐ [圖] 另一件商品…                    │
│ ─────────────────────────────────── │
│ 優惠券  ┌──────────┐ ┌────┐          │
│         │ SAVE100  │ │套用│          │
│         └──────────┘ └────┘          │
│ ─────────────────────────────────── │
│ 小計（勾選 3 件）        NT$26.82     │
│ 優惠券 SAVE100            NT$0.00     │
│   ✗ 未達 NT$1,000 門檻，還需 NT$973.18 │
│ 運費                      NT$60.00    │
├───────────────────────────────────────┤
│ ☑ 全選        總計 NT$86.82  去結帳(3)│
└───────────────────────────────────────┘
```

### 每一列（`CartLineTile`）顯示

- 勾選框
- 縮圖（正方形，用提升到 `shared/widgets/` 的 `ProductImage`）
- 標題（最多兩行，超出以 `…` 表示）
- 單價；`hasDiscount` 時在旁邊以刪除線標示 `originalPrice`
- 該列小計 `lineTotal`
- 數量控制 `QuantityStepper`
- 刪除圖示

### `QuantityStepper`

- ⊖ / 數字 / ⊕ 三段。中間數字**純顯示、不可輸入**
- `quantity == 1` 時按 ⊖ → 觸發移除確認對話框（「要移除這件商品嗎？」／取消／移除）
- `quantity == maxQuantity` 時 ⊕ 停用（灰）並提示「已達庫存上限」

### 行為

- 空車時 body 換成 `CartEmptyView`（圖示 + 「購物車是空的」+「去逛逛」按鈕導回 `/products`），AppBar 的「清空」與底部結帳列都不出現
- 「清空」需確認對話框
- 刪除單一項目需確認對話框
- 勾選變動後小計／券折抵／運費／總計即時重算
- 「全選」勾選框反映目前是否全部項目都已勾選
- `selectedQuantity == 0` 時「去結帳」停用
- 券碼輸入為空就按套用 → 提示「請輸入優惠券代碼」，不呼叫 service
- 券套用成功後，輸入區換成「已套用 SAVE100 · 滿 NT$1,000 折 NT$100」+「移除」

---

## 畫面二：訂單確認

路徑 `/cart/confirm`。

- 唯讀列出**勾選**項目（縮圖、標題、單價 × 數量、該列小計），不可調整數量、不可勾選
- 金額明細與購物車頁完全一致（同一個 `cartSummaryProvider`）
- 「確認下單」→ 呼叫 `removeSelected()`（移除勾選項目 + 清券）→ 導回 `/products` 並提示「訂單已送出」
  - **未勾選的商品留在車上** —— 使用者沒結帳的東西不該消失
- 若被 deep link 直接開啟而沒有可結帳項目 → 頁面自己顯示「沒有可結帳的商品」+ 返回鈕，不靠 router redirect

---

## 商品頁的入口改動

現有 product feature 只動這幾處：

| 位置 | 現況 | 改為 |
|---|---|---|
| `product_list_page.dart` AppBar 購物車圖示 | `_showCartMessage()` 彈 SnackBar | 導航到 `/cart`；圖示外包 Flutter 內建 `Badge` 顯示 `cartItemCountProvider`，0 件時不顯示徽章 |
| `product_detail_page.dart` `onAddToCart` | SnackBar「已加入購物車」 | `add(product.toCartItem())`。成功 → SnackBar「已加入購物車」+ action「查看」導向 `/cart`；回 `false` → SnackBar「已達庫存上限」 |
| `product_detail_page.dart` `onBuyNow` | SnackBar「立即購買功能尚未開放」 | 同上的加入邏輯，成功後直接導向 `/cart` |
| `product_price.dart` | 自帶 `formatTwdPrice` | 改 import `shared/widgets/price_text.dart`，函式行為不變 |

`ProductDetailActionBar` 已有 `purchasable` 邏輯，售完商品的兩顆主按鈕本來就按不下去，所以 `stockLimit <= 0` 在正常流程中不會發生 —— `CartNotifier.add` 的防守是為了讓 provider 單元測試能直接驗證這條邊界。

---

## 路由

```dart
static const String cart = '/cart';
static const String orderConfirm = '$cart/confirm';
```

兩者都註冊為 top-level `GoRoute`（path 寫全路徑），比照現有 `productDetail = '$products/detail'` 的作法。不需要傳參數 —— 兩個頁面都從 `cartProvider` 讀狀態。

---

## 錯誤與提示訊息

全部繁體中文，不得出現技術細節。

| 情境 | 訊息 |
|---|---|
| 券碼輸入為空 | 請輸入優惠券代碼 |
| 券碼查不到（`notFound`） | 無此優惠券代碼 |
| 券已套用但未達門檻 | 未達 NT$X 門檻，還需 NT$Y |
| 券已套用但未勾選任何商品 | 請先勾選要結帳的商品 |
| 數量已達庫存上限 | 已達庫存上限 |
| 加入購物車成功 | 已加入購物車（附「查看」動作） |
| 下單成功 | 訂單已送出 |
| 訂單確認頁無可結帳項目 | 沒有可結帳的商品 |

---

## 驗證方式

- `flutter analyze` —— 0 error、無新增 warning
- `flutter test` —— 全數通過
- 手動執行 App 確認：加入購物車 → 徽章件數更新 → 調整數量 → 取消勾選觀察金額變化 → 套用 `SAVE100` 觀察門檻提示 → 加到滿 1,000 觀察免運 → 下單後未勾選商品仍在車上

### 測試檔清單

```
test/shared/models/money_test.dart
    roundToCents：一般值 / 第三位小數進位 / NaN 與 Infinity 退回 0

test/shared/models/cart_item_test.dart
    lineTotal / maxQuantity（stock 小於與大於 99 兩種）/ hasDiscount

test/shared/models/coupon_test.dart
    fromJson / toJson 往返 / type 未知值落到 fixedAmount / maxDiscount 為 null

test/shared/models/cart_summary_test.dart
    ★ 上方「邊界」表逐條，加上兩種券型別的正常路徑

test/shared/providers/cart_provider_test.dart
    add 新增 / add 累加 / add 達上限回 false / add stockLimit<=0 回 false
    setQuantity clamp / increase 上限 / decrease 在 1 不動作
    remove / clear（含清券）/ removeSelected（保留未勾選）
    toggleSelected / setAllSelected / applyCoupon / removeCoupon
    cartItemCountProvider 不受勾選影響

test/features/cart/data/services/coupon_local_service_test.dart
    找到（含小寫與前後空白的券碼）/ 找不到時 Failure.message 為「無此優惠券代碼」

test/features/cart/presentation/providers/coupon_apply_provider_test.dart
    空字串不呼叫 service 並回「請輸入優惠券代碼」
    成功時券進入 cartProvider 且錯誤為 null / 失敗時錯誤有訊息且券沒進購物車

test/features/cart/presentation/pages/cart_page_test.dart
    空車顯示 CartEmptyView 且無結帳列 / 有車顯示列數
    取消勾選後總計變化 / 未勾選時去結帳停用

test/features/cart/presentation/pages/order_confirm_page_test.dart
    只列出勾選項目 / 無可結帳項目時的空狀態

test/features/cart/presentation/widgets/quantity_stepper_test.dart
    達上限時 ⊕ 停用 / quantity 為 1 時 ⊖ 觸發 onRequestRemove

test/features/cart/presentation/widgets/cart_summary_panel_test.dart
    免運時顯示運費折抵列 / 未達門檻時顯示券的原因列

test/helpers/cart_fixtures.dart
    比照現有 product_fixtures.dart 提供 CartItem 與 Coupon 假資料
```
