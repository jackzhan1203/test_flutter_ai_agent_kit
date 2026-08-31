# 購物車功能 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在既有商品瀏覽功能上加入純記憶體購物車，含數量控制、勾選部分結帳、優惠券折抵、滿額免運與訂單確認。

**Architecture:** 購物車狀態與 model 提升到 `lib/shared/`（因為 product 與 cart 兩個 feature 都要用，而專案禁止 feature 互相 import），畫面留在 `lib/features/cart/`。`CartItem` 存加入當下的商品快照而非 `Product`，因此 cart 不依賴 product feature。金額計算收斂成一個純函式 `CartSummary.from`，不碰 provider 也不碰 `BuildContext`。

**Tech Stack:** Flutter + Riverpod 3（手寫 provider，無 codegen）+ go_router + mocktail。無新增套件。

**Spec:** `spec/2026-08-28-shopping-cart.md`

## Global Constraints

以下每一條適用於**所有** task，不再逐項重複：

- UI 文字、註解、doc comment、錯誤訊息一律**繁體中文**。
- import 用 package 絕對路徑 `package:test_flutter_ai_agent_kit/...`，不用相對路徑（測試檔 import helper 除外，沿用既有測試的相對寫法）。
- 顏色只能取自 `AppColors`，禁 `Color(0xFF...)`、禁 `Colors.xxx`。
- 資料層一律回傳 `Result<T>`。`Failure` 的簽章是 `Failure({required String message, String? code})`，**不包 `AppException`**。
- **不使用任何 codegen**：禁 freezed / json_serializable / build_runner / riverpod_generator。
- model 手寫 `final` 欄位 + 建構子；`fromJson` / `toJson` / `copyWith` / `==` **按需要決定**，不是每個都寫（先例：`ProductQuery` 刻意不寫 `fromJson`）。
- 非 null 欄位用 `required`；狀態類別（`CartState`）可比照 `ProductQuery` 給預設值。
- Page 不得直接碰 service、`ApiClient` 或 dio；provider 內不得出現 `BuildContext` / `Navigator` / `showDialog`。
- provider 預設 `autoDispose`；**`cartProvider` 例外，不加** —— 購物車要跨頁存活。
- 測試不測單純的 getter、`copyWith`、`toString`；一個 `test()` 只驗一個情境；禁條件式斷言。
- 測試容器一律用 `createContainer()`（`test/helpers/provider_container.dart`），它已關掉 Riverpod 3 的自動 retry。
- 每個 task 結束跑 `flutter analyze`，必須 **0 error**。
- **commit 前先問使用者**（AGENTS.md 硬規則 5）。各 task 的最後一步附上完整 commit 指令，但執行前要先取得同意。

### 驗證指令

| 目的 | 指令 |
|---|---|
| 靜態檢查 | `flutter analyze` |
| 全部測試 | `flutter test` |
| 單一測試檔 | `flutter test test/path/to/file_test.dart` |
| 單一測試 | `flutter test --name "<測試名稱>"` |

---

## Task 1: 共用金額與圖片元件搬家

把 `formatTwdPrice` 與 `ProductImage` 提升到 `shared/`，並新增 `roundToCents`。**這個 task 不新增任何行為** —— 現有測試全綠就是它的驗證。

**Files:**
- Create: `lib/shared/models/money.dart`
- Create: `lib/shared/widgets/price_text.dart`
- Create: `lib/shared/widgets/product_image.dart`
- Delete: `lib/features/product/presentation/widgets/product_image.dart`
- Modify: `lib/features/product/presentation/widgets/product_price.dart`（移除 `formatTwdPrice`，改 import）
- Modify: `lib/features/product/presentation/pages/product_detail_page.dart:11`（加 `price_text.dart` import）
- Modify: `lib/features/product/presentation/widgets/product_grid_card.dart:5`（`product_image.dart` 路徑）
- Modify: `lib/features/product/presentation/widgets/product_list_tile.dart:5`（同上）
- Modify: `lib/features/product/presentation/widgets/product_image_carousel.dart:3`（同上）
- Create: `test/shared/models/money_test.dart`
- Create: `test/shared/widgets/price_text_test.dart`（從 `test/features/product/presentation/widgets/product_price_test.dart` 搬來）
- Delete: `test/features/product/presentation/widgets/product_price_test.dart`

**Interfaces:**
- Consumes: 無（第一個 task）
- Produces:
  - `double roundToCents(double value)` —— `lib/shared/models/money.dart`
  - `String formatTwdPrice(double value)` —— `lib/shared/widgets/price_text.dart`
  - `class ProductImage extends StatelessWidget { ProductImage({required String url, BoxFit fit = BoxFit.cover, Key? key}) }` —— `lib/shared/widgets/product_image.dart`

- [ ] **Step 1: 建立 `money.dart` 與它的失敗測試**

新增 `lib/shared/models/money.dart`：

```dart
/// 把金額 round 到「分」（小數兩位）。
///
/// 購物車所有金額都建立在 round 過的值上，畫面「各列相加 = 小計」才會成立。
/// 若全程保留 double 精度、只在顯示時取兩位，使用者拿計算機加會發現差一分錢
/// （`8.9427 × 3 = 26.83`，但畫面上的 `8.94 × 3 = 26.82`）。
///
/// 非有限數退回 0 —— `(double.nan * 100).round()` 會拋 `UnsupportedError`。
/// 這一層防守是為了純函式的單元測試，實務上 `Product.fromJson` 不會產生 NaN。
///
/// 這是**數值換算（業務規則）**，不是顯示格式，所以住在 `models/` 而非 `widgets/`
/// —— 判準與 `Product.discountedPrice` 的註解相同。
double roundToCents(double value) {
  if (!value.isFinite) return 0;
  return (value * 100).round() / 100;
}
```

新增 `test/shared/models/money_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/money.dart';

void main() {
  group('roundToCents', () {
    test('一般金額保留兩位小數', () {
      expect(roundToCents(8.9427), 8.94);
      expect(roundToCents(26.82), 26.82);
      expect(roundToCents(0), 0);
    });

    test('第三位小數四捨五入', () {
      expect(roundToCents(8.945), 8.95);
      expect(roundToCents(8.944), 8.94);
    });

    test('浮點乘法的尾差被吃掉', () {
      // 8.94 * 3 在 IEEE754 下可能落在 26.819999999999997。
      expect(roundToCents(8.94 * 3), 26.82);
    });

    test('負數同樣四捨五入', () {
      expect(roundToCents(-8.945), -8.95);
    });

    test('NaN 與 Infinity 退回 0，不拋例外', () {
      expect(roundToCents(double.nan), 0);
      expect(roundToCents(double.infinity), 0);
      expect(roundToCents(double.negativeInfinity), 0);
    });
  });
}
```

- [ ] **Step 2: 跑測試確認通過**

Run: `flutter test test/shared/models/money_test.dart`
Expected: PASS（5 個測試）

若 `roundToCents(-8.945)` 失敗，是因為 `-894.5.round()` 在 Dart 中往 `-895`（遠離零）取整 —— 這正是預期行為，測試值不必改。

- [ ] **Step 3: 把 `formatTwdPrice` 搬到 `shared/widgets/price_text.dart`**

新增 `lib/shared/widgets/price_text.dart`，內容是從 `lib/features/product/presentation/widgets/product_price.dart` **原封不動剪過來**的 `formatTwdPrice`（含它上方整段 doc comment），只把第一行的說明改成不再提「[ProductPrice] 的私有方法」：

```dart
/// 把金額格式化成「NT$ + 千分位 + 兩位小數」，例如 `NT$1,299.00`。
///
/// 放在 `shared/` 是因為商品頁與購物車頁都要用；頂層函式而非某個 Widget 的私有方法
/// —— 詳情頁的橘底促銷區、購物車的金額明細各有自己的版面，
/// 共用的是**格式規則**不是版面。
///
/// 邊界：`0` → `NT$0.00`、`-50` → `-NT$50.00`（負號在幣別前）、
/// `NaN` / `Infinity` → `NT$0.00`。
String formatTwdPrice(double value) {
  // 價格是後端數值運算的結果，NaN / Infinity 會讓 toStringAsFixed 拋例外。
  if (!value.isFinite) return 'NT\$0.00';

  // 必須先取兩位小數再拆整數部分：999.999 會進位成 1000.00，
  // 先 truncate 再各自處理會得到錯的「999」。
  final fixed = value.toStringAsFixed(2);
  final digits = fixed.startsWith('-') ? fixed.substring(1) : fixed;
  // 四捨五入後等於 0 時不加負號，避免出現「-NT$0.00」。
  final isNegative = fixed.startsWith('-') && digits != '0.00';

  final dotIndex = digits.indexOf('.');
  final integerPart = digits.substring(0, dotIndex);
  final decimalPart = digits.substring(dotIndex + 1);

  final grouped = StringBuffer();
  for (var i = 0; i < integerPart.length; i++) {
    if (i > 0 && (integerPart.length - i) % 3 == 0) grouped.write(',');
    grouped.write(integerPart[i]);
  }

  return '${isNegative ? '-' : ''}NT\$$grouped.$decimalPart';
}
```

從 `product_price.dart` 刪掉這個函式與它的 doc comment，並在檔案頂端加上：

```dart
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';
```

`product_detail_page.dart` 也用到 `formatTwdPrice`（第 252、282 行），它原本靠 import `product_price.dart` 取得，現在要自己加同一行 import。

- [ ] **Step 4: 搬 `formatTwdPrice` 的測試**

把 `test/features/product/presentation/widgets/product_price_test.dart` 整檔搬到 `test/shared/widgets/price_text_test.dart`，只改 import 那一行：

```dart
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';
```

測試內容一個字都不動 —— 行為沒變，測試就不該變。刪掉舊檔。

- [ ] **Step 5: 搬 `ProductImage`**

`git mv lib/features/product/presentation/widgets/product_image.dart lib/shared/widgets/product_image.dart`，檔案內容**完全不改**（它只 import `material.dart` 與 `app_colors.dart`，沒有任何 product 相依）。

把這三支檔案的 import 從 `features/product/presentation/widgets/product_image.dart` 改成 `shared/widgets/product_image.dart`：

- `lib/features/product/presentation/widgets/product_grid_card.dart:5`
- `lib/features/product/presentation/widgets/product_list_tile.dart:5`
- `lib/features/product/presentation/widgets/product_image_carousel.dart:3`

- [ ] **Step 6: 全量驗證**

Run: `flutter analyze`
Expected: 0 error

Run: `flutter test`
Expected: 全部通過。原有 20 支測試檔的結果不變，加上新的 `money_test.dart`。

這一步是整個 task 的重點：搬家沒有改任何行為，所以**既有測試必須全綠**。若有紅燈，代表搬漏了 import 或改到了內容。

- [ ] **Step 7: 請求同意後 commit**

```bash
git add lib/shared/ lib/features/product/ test/shared/ test/features/product/
git rm --cached test/features/product/presentation/widgets/product_price_test.dart
git commit -m "refactor: 將 formatTwdPrice 與 ProductImage 提升到 shared，新增 roundToCents"
```

---

## Task 2: `Coupon` 與 `ShippingPolicy`

**Files:**
- Create: `lib/shared/models/coupon.dart`
- Create: `lib/shared/models/shipping_policy.dart`
- Create: `test/shared/models/coupon_test.dart`

**Interfaces:**
- Consumes: 無
- Produces:
  - `enum CouponType { fixedAmount, percentage }`
  - `class Coupon` —— 欄位 `String code`、`String label`、`CouponType type`、`double value`、`double minSpend`、`double? maxDiscount`；有 `fromJson` / `toJson` / `copyWith`
  - `class ShippingPolicy` —— 欄位 `double fee`、`double freeThreshold`；`static const ShippingPolicy standard`

- [ ] **Step 1: 寫失敗的 `Coupon` 測試**

新增 `test/shared/models/coupon_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

Map<String, dynamic> couponJson({
  String code = 'SAVE100',
  String type = 'fixedAmount',
  num value = 100,
  num minSpend = 1000,
  num? maxDiscount,
}) {
  return {
    'code': code,
    'label': '滿 NT\$1,000 折 NT\$100',
    'type': type,
    'value': value,
    'minSpend': minSpend,
    'maxDiscount': maxDiscount,
  };
}

void main() {
  group('Coupon.fromJson', () {
    test('解析固定金額券', () {
      final coupon = Coupon.fromJson(couponJson());

      expect(coupon.code, 'SAVE100');
      expect(coupon.type, CouponType.fixedAmount);
      expect(coupon.value, 100);
      expect(coupon.minSpend, 1000);
      expect(coupon.maxDiscount, isNull);
    });

    test('解析百分比券的折抵上限', () {
      final coupon = Coupon.fromJson(
        couponJson(type: 'percentage', value: 15, minSpend: 500, maxDiscount: 300),
      );

      expect(coupon.type, CouponType.percentage);
      expect(coupon.maxDiscount, 300);
    });

    test('JSON 數字是整數時仍轉成 double', () {
      final coupon = Coupon.fromJson(couponJson(value: 100, minSpend: 1000));

      expect(coupon.value, isA<double>());
      expect(coupon.minSpend, isA<double>());
    });

    test('type 是未知值時落到 fixedAmount 而不是解析失敗', () {
      final coupon = Coupon.fromJson(couponJson(type: 'buyOneGetOne'));

      expect(coupon.type, CouponType.fixedAmount);
    });

    test('minSpend 欄位缺失時視為無門檻', () {
      final json = couponJson()..remove('minSpend');

      expect(Coupon.fromJson(json).minSpend, 0);
    });
  });

  group('Coupon.toJson', () {
    test('與 fromJson 對稱，往返後欄位不變', () {
      final json = couponJson(
        type: 'percentage',
        value: 15,
        minSpend: 500,
        maxDiscount: 300,
      );
      final restored = Coupon.fromJson(Coupon.fromJson(json).toJson());

      expect(restored.code, 'SAVE100');
      expect(restored.type, CouponType.percentage);
      expect(restored.value, 15);
      expect(restored.minSpend, 500);
      expect(restored.maxDiscount, 300);
    });
  });
}
```

- [ ] **Step 2: 跑測試確認失敗**

Run: `flutter test test/shared/models/coupon_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../coupon.dart'`

- [ ] **Step 3: 實作 `Coupon`**

新增 `lib/shared/models/coupon.dart`：

```dart
/// 優惠券的折抵方式。
enum CouponType { fixedAmount, percentage }

/// 未知的型別字串一律落到 [CouponType.fixedAmount]，不拋例外 ——
/// 判準與 `Product` 的 `availabilityStatus` 相同：後端新增型別時不該讓解析整個失敗。
/// 選 fixedAmount 是最保守的解讀（折抵金額就是 value，不會意外折掉一個百分比）。
CouponType _typeFrom(String? raw) => switch (raw) {
      'percentage' => CouponType.percentage,
      _ => CouponType.fixedAmount,
    };

String _typeTo(CouponType type) => switch (type) {
      CouponType.fixedAmount => 'fixedAmount',
      CouponType.percentage => 'percentage',
    };

/// 優惠券。
///
/// **券不知道購物車小計** —— 門檻是否滿足、實際折抵多少由 `CartSummary.from` 判斷。
/// 這裡只描述券本身的規則。
class Coupon {
  /// 券碼，一律大寫儲存。使用者輸入的字串在資料層比對前會 trim 並轉大寫。
  final String code;

  /// 顯示給使用者的繁中說明，如「滿 NT$1,000 折 NT$100」。
  final String label;

  final CouponType type;

  /// [CouponType.fixedAmount] 時是折抵金額；
  /// [CouponType.percentage] 時是折扣百分比（`15` 表示折 15%）。
  final double value;

  /// 使用門檻，比較對象是**優惠券折抵前**的小計。`0` 代表無門檻。
  final double minSpend;

  /// 折抵上限，僅 [CouponType.percentage] 使用。`null` 代表無上限。
  final double? maxDiscount;

  const Coupon({
    required this.code,
    required this.label,
    required this.type,
    required this.value,
    required this.minSpend,
    this.maxDiscount,
  });

  factory Coupon.fromJson(Map<String, dynamic> json) {
    return Coupon(
      code: json['code'] as String,
      label: json['label'] as String,
      type: _typeFrom(json['type'] as String?),
      // JSON 數字欄位可能是 int 或 double，統一轉成 double。
      value: (json['value'] as num).toDouble(),
      minSpend: (json['minSpend'] as num?)?.toDouble() ?? 0,
      maxDiscount: (json['maxDiscount'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'label': label,
        'type': _typeTo(type),
        'value': value,
        'minSpend': minSpend,
        'maxDiscount': maxDiscount,
      };

  Coupon copyWith({
    String? code,
    String? label,
    CouponType? type,
    double? value,
    double? minSpend,
    double? maxDiscount,
  }) {
    return Coupon(
      code: code ?? this.code,
      label: label ?? this.label,
      type: type ?? this.type,
      value: value ?? this.value,
      minSpend: minSpend ?? this.minSpend,
      maxDiscount: maxDiscount ?? this.maxDiscount,
    );
  }
}
```

- [ ] **Step 4: 跑測試確認通過**

Run: `flutter test test/shared/models/coupon_test.dart`
Expected: PASS（6 個測試）

- [ ] **Step 5: 實作 `ShippingPolicy`**

新增 `lib/shared/models/shipping_policy.dart`：

```dart
/// 運費政策：固定運費 + 滿額免運。
///
/// 做成 model 而不是兩個裸常數，是為了讓 `CartSummary.from` 的測試能注入不同政策，
/// 不必把 60 / 1,000 這兩個數字綁死在計算邏輯裡。
///
/// 刻意不寫 `fromJson` / `toJson`：這不是後端回傳的資料，寫了就是死碼
/// —— 判準與 `ProductQuery` 相同。
class ShippingPolicy {
  /// 運費。
  final double fee;

  /// 免運門檻，比較對象是**優惠券折抵前**的小計。
  final double freeThreshold;

  const ShippingPolicy({required this.fee, required this.freeThreshold});

  /// App 實際使用的政策：運費 NT$60，滿 NT$1,000 免運。
  static const ShippingPolicy standard =
      ShippingPolicy(fee: 60, freeThreshold: 1000);

  ShippingPolicy copyWith({double? fee, double? freeThreshold}) {
    return ShippingPolicy(
      fee: fee ?? this.fee,
      freeThreshold: freeThreshold ?? this.freeThreshold,
    );
  }
}
```

`ShippingPolicy` 沒有邏輯，因此**不寫測試** —— 它的行為完全由 Task 4 的 `CartSummary` 測試涵蓋。

- [ ] **Step 6: 驗證**

Run: `flutter analyze`
Expected: 0 error

- [ ] **Step 7: 請求同意後 commit**

```bash
git add lib/shared/models/coupon.dart lib/shared/models/shipping_policy.dart test/shared/models/coupon_test.dart
git commit -m "feat: 新增 Coupon 與 ShippingPolicy model"
```

---

## Task 3: `CartItem` 與 `Product.toCartItem()`

**Files:**
- Create: `lib/shared/models/cart_item.dart`
- Create: `lib/features/product/data/models/product_cart_x.dart`
- Create: `test/shared/models/cart_item_test.dart`
- Create: `test/helpers/cart_fixtures.dart`
- Create: `test/features/product/data/models/product_cart_x_test.dart`

**Interfaces:**
- Consumes: `roundToCents` (Task 1)
- Produces:
  - `class CartItem` —— 欄位 `int productId`、`String title`、`String thumbnail`、`double unitPrice`、`double originalPrice`、`int stockLimit`、`int quantity`、`bool selected`（全部 `required`）；getter `double lineTotal`、`int maxQuantity`、`bool hasDiscount`；有 `copyWith`
  - `extension ProductCartX on Product { CartItem toCartItem() }`
  - `CartItem cartItem({...})` 測試假資料工廠 —— `test/helpers/cart_fixtures.dart`

- [ ] **Step 1: 建立測試假資料工廠**

新增 `test/helpers/cart_fixtures.dart`：

```dart
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 購物車的一列假資料。
///
/// 預設值刻意選 `unitPrice: 8.94` / `originalPrice: 9.99` —— 與
/// `product_fixtures.dart` 的 `price: 9.99, discountPercentage: 10.48` 換算後一致，
/// 兩份假資料因此可以互相對照。
CartItem cartItem({
  int productId = 1,
  String title = '測試商品',
  double unitPrice = 8.94,
  double originalPrice = 9.99,
  int stockLimit = 99,
  int quantity = 1,
  bool selected = true,
}) {
  return CartItem(
    productId: productId,
    title: title,
    thumbnail: 'https://example.com/thumbnail.webp',
    unitPrice: unitPrice,
    originalPrice: originalPrice,
    stockLimit: stockLimit,
    quantity: quantity,
    selected: selected,
  );
}

/// 固定金額券：滿 NT$1,000 折 NT$100。
const Coupon fixedCoupon = Coupon(
  code: 'SAVE100',
  label: '滿 NT\$1,000 折 NT\$100',
  type: CouponType.fixedAmount,
  value: 100,
  minSpend: 1000,
);

/// 百分比券：滿 NT$500 打 85 折，最高折 NT$300。
const Coupon percentCoupon = Coupon(
  code: 'PCT15',
  label: '滿 NT\$500 打 85 折（最高折 NT\$300）',
  type: CouponType.percentage,
  value: 15,
  minSpend: 500,
  maxDiscount: 300,
);
```

- [ ] **Step 2: 寫失敗的 `CartItem` 測試**

新增 `test/shared/models/cart_item_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/cart_fixtures.dart';

void main() {
  group('CartItem.lineTotal', () {
    test('單價乘數量', () {
      expect(cartItem(unitPrice: 8.94, quantity: 3).lineTotal, 26.82);
    });

    test('浮點乘法的尾差不會外洩', () {
      // 8.94 * 7 = 62.580000000000005，不 round 的話畫面會出現差一分錢。
      expect(cartItem(unitPrice: 8.94, quantity: 7).lineTotal, 62.58);
    });
  });

  group('CartItem.maxQuantity', () {
    test('庫存小於 99 時上限是庫存', () {
      expect(cartItem(stockLimit: 5).maxQuantity, 5);
    });

    test('庫存大於 99 時上限是 99', () {
      expect(cartItem(stockLimit: 300).maxQuantity, 99);
    });

    test('庫存恰好 99 時上限是 99', () {
      expect(cartItem(stockLimit: 99).maxQuantity, 99);
    });
  });

  group('CartItem.hasDiscount', () {
    test('原價高於單價時有折扣', () {
      expect(cartItem(unitPrice: 8.94, originalPrice: 9.99).hasDiscount, isTrue);
    });

    test('原價等於單價時沒有折扣', () {
      expect(cartItem(unitPrice: 9.99, originalPrice: 9.99).hasDiscount, isFalse);
    });
  });
}
```

- [ ] **Step 3: 跑測試確認失敗**

Run: `flutter test test/shared/models/cart_item_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../cart_item.dart'`

- [ ] **Step 4: 實作 `CartItem`**

新增 `lib/shared/models/cart_item.dart`：

```dart
import 'dart:math';

import 'package:test_flutter_ai_agent_kit/shared/models/money.dart';

/// 單一數量上限。庫存再多也不讓使用者一次買超過這個數。
const int _quantityCap = 99;

/// 購物車裡的一列商品。
///
/// 存的是**加入當下的商品快照**而不是 `Product`：購物車因此完全不依賴 product
/// feature（專案禁止 feature 互相 import），也不必為了六個欄位扛著整包 reviews 陣列。
///
/// 純記憶體購物車不重新向 API 校驗庫存與價格，所以快照就是唯一事實 ——
/// 這是規格明確排除的範圍，不是疏漏。
///
/// 刻意不寫 `fromJson` / `toJson`：購物車不做本地儲存，沒有序列化需求。
/// 也不寫 `==` / `hashCode` —— 專案只有 `ProductQuery` 需要值比較（它當 family key），
/// 這裡沒有那個需求，測試改為逐一斷言欄位。
class CartItem {
  final int productId;
  final String title;
  final String thumbnail;

  /// 加入當下的折扣後單價，已 round 到分。
  final double unitPrice;

  /// 加入當下的原價，已 round 到分。用來顯示刪除線。
  final double originalPrice;

  /// 加入當下的庫存。
  final int stockLimit;

  final int quantity;

  /// 是否勾選結帳。小計、優惠券、運費、總計全部只算勾選的項目。
  final bool selected;

  const CartItem({
    required this.productId,
    required this.title,
    required this.thumbnail,
    required this.unitPrice,
    required this.originalPrice,
    required this.stockLimit,
    required this.quantity,
    required this.selected,
  });

  /// 這一列的金額。
  ///
  /// 乘完要再 round 一次：`unitPrice` 雖已是分為單位，`8.94 * 7` 在 IEEE754 下
  /// 仍會得到 `62.580000000000005`。不 round 的話畫面會出現差一分錢，
  /// 測試也無法用精確值斷言。
  double get lineTotal => roundToCents(unitPrice * quantity);

  /// 數量上限：庫存與 [_quantityCap] 取小。
  int get maxQuantity => min(stockLimit, _quantityCap);

  /// 是否有折扣（決定要不要顯示加刪除線的原價）。
  bool get hasDiscount => originalPrice > unitPrice;

  CartItem copyWith({
    int? productId,
    String? title,
    String? thumbnail,
    double? unitPrice,
    double? originalPrice,
    int? stockLimit,
    int? quantity,
    bool? selected,
  }) {
    return CartItem(
      productId: productId ?? this.productId,
      title: title ?? this.title,
      thumbnail: thumbnail ?? this.thumbnail,
      unitPrice: unitPrice ?? this.unitPrice,
      originalPrice: originalPrice ?? this.originalPrice,
      stockLimit: stockLimit ?? this.stockLimit,
      quantity: quantity ?? this.quantity,
      selected: selected ?? this.selected,
    );
  }
}
```

- [ ] **Step 5: 跑測試確認通過**

Run: `flutter test test/shared/models/cart_item_test.dart`
Expected: PASS（7 個測試）

- [ ] **Step 6: 寫 `toCartItem()` 的失敗測試**

新增 `test/features/product/data/models/product_cart_x_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_cart_x.dart';

import '../../../../helpers/product_fixtures.dart';

void main() {
  group('Product.toCartItem', () {
    test('帶出商品快照，數量 1 且預設勾選', () {
      final item = Product.fromJson(productJson(id: 7, title: '洗面乳')).toCartItem();

      expect(item.productId, 7);
      expect(item.title, '洗面乳');
      expect(item.quantity, 1);
      expect(item.selected, isTrue);
    });

    test('單價取折扣後價格並 round 到分', () {
      // price 9.99、discountPercentage 10.48 → 8.9427... → 8.94
      final item = Product.fromJson(productJson()).toCartItem();

      expect(item.unitPrice, 8.94);
      expect(item.originalPrice, 9.99);
      expect(item.hasDiscount, isTrue);
    });

    test('沒有折扣時單價等於原價', () {
      final item =
          Product.fromJson(productJson(discountPercentage: 0)).toCartItem();

      expect(item.unitPrice, 9.99);
      expect(item.hasDiscount, isFalse);
    });

    test('庫存直接帶入當上限依據', () {
      final item = Product.fromJson(productJson(stock: 5)).toCartItem();

      expect(item.stockLimit, 5);
      expect(item.maxQuantity, 5);
    });
  });
}
```

- [ ] **Step 7: 跑測試確認失敗**

Run: `flutter test test/features/product/data/models/product_cart_x_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../product_cart_x.dart'`

- [ ] **Step 8: 實作 extension**

新增 `lib/features/product/data/models/product_cart_x.dart`：

```dart
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/money.dart';

/// `Product` → `CartItem` 的轉換。
///
/// 刻意放在 **product 這一側**：依賴方向是 product → shared，符合專案規則。
/// 若反過來寫成 `CartItem.fromProduct(product)`，`shared/` 就會反向依賴
/// product feature —— 那是明文禁止的。
extension ProductCartX on Product {
  /// 以目前的商品資料建立購物車項目：數量 1、預設勾選。
  ///
  /// 金額在此處就 round 到分，之後購物車的所有運算都建立在可顯示的精確值上。
  CartItem toCartItem() {
    return CartItem(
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
}
```

- [ ] **Step 9: 跑測試確認通過**

Run: `flutter test test/features/product/data/models/product_cart_x_test.dart`
Expected: PASS（4 個測試）

- [ ] **Step 10: 驗證**

Run: `flutter analyze`
Expected: 0 error

- [ ] **Step 11: 請求同意後 commit**

```bash
git add lib/shared/models/cart_item.dart lib/features/product/data/models/product_cart_x.dart test/shared/models/cart_item_test.dart test/features/product/data/models/product_cart_x_test.dart test/helpers/cart_fixtures.dart
git commit -m "feat: 新增 CartItem 與 Product.toCartItem 轉換"
```

---

## Task 4: `CartSummary.from` — 金額計算核心

這是整個 feature 最該被測透的 task：純函式、無依賴、算錯很痛。

**Files:**
- Create: `lib/shared/models/cart_summary.dart`
- Create: `test/shared/models/cart_summary_test.dart`

**Interfaces:**
- Consumes: `CartItem` (Task 3)、`Coupon` / `CouponType` / `ShippingPolicy` (Task 2)、`roundToCents` (Task 1)
- Produces:
  - `enum CouponIssue { belowMinSpend, noSelectedItems }`
  - `class CartSummary` —— 欄位 `int selectedQuantity`、`double subtotal`、`double couponDiscount`、`double shippingFee`、`double shippingDiscount`、`double total`、`CouponIssue? couponIssue`
  - `factory CartSummary.from({required List<CartItem> items, required Coupon? coupon, ShippingPolicy policy = ShippingPolicy.standard})`

- [ ] **Step 1: 寫失敗的計算測試**

新增 `test/shared/models/cart_summary_test.dart`。這份測試把 spec 的邊界表逐條釘住，一個 `test()` 只驗一件事：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/shipping_policy.dart';

import '../../helpers/cart_fixtures.dart';

/// 便利包裝：預設用 standard 政策（運費 60、滿 1,000 免運）。
CartSummary summaryOf(List<CartItem> items, {Coupon? coupon, ShippingPolicy? policy}) {
  return CartSummary.from(
    items: items,
    coupon: coupon,
    policy: policy ?? ShippingPolicy.standard,
  );
}

void main() {
  group('小計只算勾選項目', () {
    test('全部勾選時是各列相加', () {
      final summary = summaryOf([
        cartItem(productId: 1, unitPrice: 100, quantity: 2),
        cartItem(productId: 2, unitPrice: 50, quantity: 1),
      ]);

      expect(summary.subtotal, 250);
      expect(summary.selectedQuantity, 3);
    });

    test('未勾選的項目不計入', () {
      final summary = summaryOf([
        cartItem(productId: 1, unitPrice: 100, quantity: 2),
        cartItem(productId: 2, unitPrice: 50, quantity: 1, selected: false),
      ]);

      expect(summary.subtotal, 200);
      expect(summary.selectedQuantity, 2);
    });

    test('各列相加等於小計，不差一分錢', () {
      final summary = summaryOf([
        cartItem(productId: 1, unitPrice: 8.94, quantity: 3),
        cartItem(productId: 2, unitPrice: 8.94, quantity: 7),
      ]);

      expect(summary.subtotal, 26.82 + 62.58);
      expect(summary.subtotal, 89.40);
    });
  });

  group('空車與全部取消勾選', () {
    test('空車時全部為 0', () {
      final summary = summaryOf([]);

      expect(summary.subtotal, 0);
      expect(summary.shippingFee, 0);
      expect(summary.total, 0);
      expect(summary.selectedQuantity, 0);
    });

    test('有商品但全部取消勾選時不收運費', () {
      final summary = summaryOf([
        cartItem(unitPrice: 100, quantity: 1, selected: false),
      ]);

      expect(summary.subtotal, 0);
      expect(summary.shippingFee, 0);
      expect(summary.total, 0);
    });

    test('全部取消勾選時已套用的券回報 noSelectedItems', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 100, quantity: 1, selected: false)],
        coupon: fixedCoupon,
      );

      expect(summary.couponDiscount, 0);
      expect(summary.couponIssue, CouponIssue.noSelectedItems);
    });
  });

  group('運費與滿額免運', () {
    test('未達門檻時收運費', () {
      final summary = summaryOf([cartItem(unitPrice: 999, quantity: 1)]);

      expect(summary.shippingFee, 60);
      expect(summary.shippingDiscount, 0);
      expect(summary.total, 1059);
    });

    test('小計恰好等於門檻時免運', () {
      final summary = summaryOf([cartItem(unitPrice: 1000, quantity: 1)]);

      expect(summary.shippingFee, 60);
      expect(summary.shippingDiscount, 60);
      expect(summary.total, 1000);
    });

    test('超過門檻時免運', () {
      final summary = summaryOf([cartItem(unitPrice: 1500, quantity: 1)]);

      expect(summary.shippingDiscount, 60);
      expect(summary.total, 1500);
    });

    test('可注入不同政策', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 300, quantity: 1)],
        policy: const ShippingPolicy(fee: 100, freeThreshold: 200),
      );

      expect(summary.shippingFee, 100);
      expect(summary.shippingDiscount, 100);
    });
  });

  group('免運門檻看的是券折抵前的小計', () {
    test('套券後金額掉到門檻以下仍然免運', () {
      // 小計 1,040 → 免運；券折 100 之後是 940，但運費不受影響。
      final summary = summaryOf(
        [cartItem(unitPrice: 1040, quantity: 1)],
        coupon: fixedCoupon,
      );

      expect(summary.subtotal, 1040);
      expect(summary.couponDiscount, 100);
      expect(summary.shippingDiscount, 60);
      expect(summary.total, 940);
    });
  });

  group('固定金額券', () {
    test('達門檻時折抵指定金額', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 1200, quantity: 1)],
        coupon: fixedCoupon,
      );

      expect(summary.couponDiscount, 100);
      expect(summary.couponIssue, isNull);
      expect(summary.total, 1100);
    });

    test('小計恰好等於門檻時券生效', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 1000, quantity: 1)],
        coupon: fixedCoupon,
      );

      expect(summary.couponDiscount, 100);
      expect(summary.couponIssue, isNull);
    });

    test('未達門檻時折抵 0 並回報原因，券不移除', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 940, quantity: 1)],
        coupon: fixedCoupon,
      );

      expect(summary.couponDiscount, 0);
      expect(summary.couponIssue, CouponIssue.belowMinSpend);
      expect(summary.total, 1000);
    });

    test('折抵金額不得超過小計', () {
      const bigCoupon = Coupon(
        code: 'BIG',
        label: '無門檻折 NT\$100',
        type: CouponType.fixedAmount,
        value: 100,
        minSpend: 0,
      );

      final summary = summaryOf(
        [cartItem(unitPrice: 50, quantity: 1)],
        coupon: bigCoupon,
      );

      expect(summary.couponDiscount, 50);
      // 商品免費了，但運費照收。
      expect(summary.total, 60);
    });
  });

  group('百分比券', () {
    test('依百分比折抵', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 1000, quantity: 1)],
        coupon: percentCoupon,
      );

      expect(summary.couponDiscount, 150);
    });

    test('折抵受 maxDiscount 上限限制', () {
      final summary = summaryOf(
        [cartItem(unitPrice: 5000, quantity: 1)],
        coupon: percentCoupon,
      );

      // 5,000 × 15% = 750，但上限是 300。
      expect(summary.couponDiscount, 300);
    });

    test('maxDiscount 為 null 時不設上限', () {
      const noCap = Coupon(
        code: 'PCT10',
        label: '全站 9 折',
        type: CouponType.percentage,
        value: 10,
        minSpend: 0,
      );

      final summary = summaryOf(
        [cartItem(unitPrice: 5000, quantity: 1)],
        coupon: noCap,
      );

      expect(summary.couponDiscount, 500);
    });

    test('折抵金額 round 到分', () {
      const odd = Coupon(
        code: 'PCT3',
        label: '全站折 3%',
        type: CouponType.percentage,
        value: 3,
        minSpend: 0,
      );

      // 26.82 × 3% = 0.8046 → 0.80
      final summary = summaryOf(
        [cartItem(unitPrice: 8.94, quantity: 3)],
        coupon: odd,
      );

      expect(summary.couponDiscount, 0.80);
    });
  });

  group('沒有套用券', () {
    test('折抵 0 且沒有 issue', () {
      final summary = summaryOf([cartItem(unitPrice: 100, quantity: 1)]);

      expect(summary.couponDiscount, 0);
      expect(summary.couponIssue, isNull);
    });
  });
}
```

- [ ] **Step 2: 跑測試確認失敗**

Run: `flutter test test/shared/models/cart_summary_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../cart_summary.dart'`

- [ ] **Step 3: 實作 `CartSummary`**

新增 `lib/shared/models/cart_summary.dart`：

```dart
import 'dart:math';

import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/money.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/shipping_policy.dart';

/// 券已套用但當下不生效的原因。
///
/// 刻意不在不生效時移除券：使用者把商品勾回來，券就自動恢復生效，
/// 不必重新輸入券碼。畫面依這個值顯示「還需多少」或「請先勾選商品」。
enum CouponIssue { belowMinSpend, noSelectedItems }

/// 購物車的金額明細。
///
/// 由 [CartSummary.from] 這個**純函式**算出：不碰 provider、不碰 `BuildContext`，
/// 輸入輸出都是值，因此可以直接單元測試每一條邊界。
///
/// 刻意不寫 `copyWith` / `fromJson` / `toJson` —— 它是計算結果，
/// 「只改其中一個欄位」沒有語意，寫了就是死碼。
class CartSummary {
  /// 勾選項目的總件數，結帳鈕顯示「去結帳(3)」用。
  final int selectedQuantity;

  /// 勾選項目的金額加總，**未扣任何折抵**。
  final double subtotal;

  /// 券的實際折抵金額。券已套用但不生效時是 0，原因見 [couponIssue]。
  final double couponDiscount;

  /// 原始運費。沒有勾選任何項目時是 0。
  final double shippingFee;

  /// 運費折抵。滿額免運時等於 [shippingFee]。
  final double shippingDiscount;

  final double total;

  final CouponIssue? couponIssue;

  const CartSummary({
    required this.selectedQuantity,
    required this.subtotal,
    required this.couponDiscount,
    required this.shippingFee,
    required this.shippingDiscount,
    required this.total,
    this.couponIssue,
  });

  /// 依勾選項目、已套用的券與運費政策算出全部金額。
  ///
  /// 順序：小計 → 券折抵 → 運費 → 總計。
  ///
  /// **免運門檻看的是券折抵「前」的小計**，券與運費因此完全解耦：
  /// 兩條規則可各自單獨測試，使用者也不會遇到「套了券反而失去免運、
  /// 結果只省到幾十元」的情況。
  ///
  /// [couponDiscount] 恆 ≤ [subtotal]、[shippingDiscount] 恆 ≤ [shippingFee]，
  /// 所以 [total] 不可能為負 —— 這是結構保證，不靠 clamp 補救。
  factory CartSummary.from({
    required List<CartItem> items,
    required Coupon? coupon,
    ShippingPolicy policy = ShippingPolicy.standard,
  }) {
    final selected = items.where((e) => e.selected);

    final selectedQuantity = selected.fold<int>(0, (sum, e) => sum + e.quantity);
    final subtotal =
        roundToCents(selected.fold<double>(0, (sum, e) => sum + e.lineTotal));

    final (couponDiscount, couponIssue) = _couponDiscountOf(coupon, subtotal);

    // 沒有可結帳的項目時不顯示運費 —— 空的訂單不該收運費。
    final shippingFee = subtotal == 0 ? 0.0 : policy.fee;
    final shippingDiscount =
        subtotal >= policy.freeThreshold ? shippingFee : 0.0;

    return CartSummary(
      selectedQuantity: selectedQuantity,
      subtotal: subtotal,
      couponDiscount: couponDiscount,
      shippingFee: shippingFee,
      shippingDiscount: shippingDiscount,
      total: roundToCents(
        subtotal - couponDiscount + shippingFee - shippingDiscount,
      ),
      couponIssue: couponIssue,
    );
  }
}

/// 算券的實際折抵金額，並回報「已套用卻不生效」的原因。
///
/// 回傳 `(折抵金額, 不生效原因)`；正常生效時原因是 `null`。
(double, CouponIssue?) _couponDiscountOf(Coupon? coupon, double subtotal) {
  if (coupon == null) return (0, null);
  if (subtotal == 0) return (0, CouponIssue.noSelectedItems);
  if (subtotal < coupon.minSpend) return (0, CouponIssue.belowMinSpend);

  final raw = switch (coupon.type) {
    CouponType.fixedAmount => coupon.value,
    CouponType.percentage => subtotal * coupon.value / 100,
  };

  final maxDiscount = coupon.maxDiscount;
  final capped = maxDiscount == null ? raw : min(raw, maxDiscount);

  // 折抵不得超過小計 —— 這一行是 total 不會變成負數的保證。
  return (roundToCents(min(capped, subtotal)), null);
}
```

- [ ] **Step 4: 跑測試確認全部通過**

Run: `flutter test test/shared/models/cart_summary_test.dart`
Expected: PASS（20 個測試）

若「各列相加等於小計」那條失敗，檢查 `lineTotal` 與 `subtotal` 是否都套了 `roundToCents`。

- [ ] **Step 5: 驗證**

Run: `flutter analyze`
Expected: 0 error

- [ ] **Step 6: 請求同意後 commit**

```bash
git add lib/shared/models/cart_summary.dart test/shared/models/cart_summary_test.dart
git commit -m "feat: 新增 CartSummary 金額計算"
```

---

## Task 5: `CouponLocalService`

**Files:**
- Create: `lib/features/cart/data/services/coupon_local_service.dart`
- Create: `test/features/cart/data/services/coupon_local_service_test.dart`

**Interfaces:**
- Consumes: `Coupon` / `CouponType` (Task 2)、`Result` / `Success` / `Failure`（既有 `lib/core/result/result.dart`）
- Produces:
  - `class CouponLocalService { const CouponLocalService(); Future<Result<Coupon>> findByCode(String code); }`
  - `final couponLocalServiceProvider = Provider<CouponLocalService>(...)`

- [ ] **Step 1: 寫失敗的 service 測試**

新增 `test/features/cart/data/services/coupon_local_service_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/data/services/coupon_local_service.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

void main() {
  const service = CouponLocalService();

  group('findByCode 找到券', () {
    test('固定金額券帶回門檻與折抵金額', () async {
      final result = await service.findByCode('SAVE100');
      final coupon = result.dataOrNull;

      expect(coupon, isNotNull);
      expect(coupon!.type, CouponType.fixedAmount);
      expect(coupon.value, 100);
      expect(coupon.minSpend, 1000);
    });

    test('百分比券帶回折抵上限', () async {
      final coupon = (await service.findByCode('PCT15')).dataOrNull;

      expect(coupon!.type, CouponType.percentage);
      expect(coupon.value, 15);
      expect(coupon.maxDiscount, 300);
    });

    test('小寫券碼一樣找得到', () async {
      expect((await service.findByCode('save100')).isSuccess, isTrue);
    });

    test('前後有空白一樣找得到', () async {
      expect((await service.findByCode('  SAVE100  ')).isSuccess, isTrue);
    });
  });

  group('findByCode 找不到券', () {
    test('回 Failure 且訊息是繁中的「無此優惠券代碼」', () async {
      final result = await service.findByCode('NOPE');

      expect(result.isSuccess, isFalse);
      expect(
        result.fold(onSuccess: (_) => '', onFailure: (message, _) => message),
        '無此優惠券代碼',
      );
    });

    test('空字串也是找不到，不拋例外', () async {
      expect((await service.findByCode('')).isSuccess, isFalse);
    });
  });
}
```

- [ ] **Step 2: 跑測試確認失敗**

Run: `flutter test test/features/cart/data/services/coupon_local_service_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../coupon_local_service.dart'`

- [ ] **Step 3: 實作 service**

新增 `lib/features/cart/data/services/coupon_local_service.dart`：

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 可用的優惠券清單。
///
/// 這五張刻意涵蓋所有計算分支：無門檻／有門檻／高門檻（驗證未達門檻的顯示）／
/// 百分比無上限／百分比有上限。
///
// TODO: 後端完成後改為呼叫 API，本清單移除
const List<Coupon> _coupons = [
  Coupon(
    code: 'SAVE50',
    label: '全站折 NT\$50',
    type: CouponType.fixedAmount,
    value: 50,
    minSpend: 0,
  ),
  Coupon(
    code: 'SAVE100',
    label: '滿 NT\$1,000 折 NT\$100',
    type: CouponType.fixedAmount,
    value: 100,
    minSpend: 1000,
  ),
  Coupon(
    code: 'BIGSPEND',
    label: '滿 NT\$5,000 折 NT\$500',
    type: CouponType.fixedAmount,
    value: 500,
    minSpend: 5000,
  ),
  Coupon(
    code: 'PCT10',
    label: '全站 9 折',
    type: CouponType.percentage,
    value: 10,
    minSpend: 0,
  ),
  Coupon(
    code: 'PCT15',
    label: '滿 NT\$500 打 85 折（最高折 NT\$300）',
    type: CouponType.percentage,
    value: 15,
    minSpend: 500,
    maxDiscount: 300,
  ),
];

/// 優惠券資料層。
///
/// 只負責回答「有沒有這個券碼」。**門檻是否滿足不在這裡判斷** ——
/// 那需要知道購物車小計，而 service 不持有任何業務狀態。
/// 門檻由 `CartSummary.from` 處理。
class CouponLocalService {
  const CouponLocalService();

  /// 依券碼查優惠券。查不到回 [Failure]，訊息可直接顯示給使用者。
  ///
  /// 比對前先去空白並轉大寫 —— 使用者手打難免有大小寫與前後空白的差異。
  Future<Result<Coupon>> findByCode(String code) async {
    final normalized = code.trim().toUpperCase();

    for (final coupon in _coupons) {
      if (coupon.code == normalized) return Success(coupon);
    }

    return const Failure<Coupon>(message: '無此優惠券代碼');
  }
}

final couponLocalServiceProvider = Provider<CouponLocalService>((ref) {
  return const CouponLocalService();
});
```

- [ ] **Step 4: 跑測試確認通過**

Run: `flutter test test/features/cart/data/services/coupon_local_service_test.dart`
Expected: PASS（6 個測試）

- [ ] **Step 5: 驗證**

Run: `flutter analyze`
Expected: 0 error

- [ ] **Step 6: 請求同意後 commit**

```bash
git add lib/features/cart/ test/features/cart/
git commit -m "feat: 新增優惠券資料層"
```

---

## Task 6: `CartState` 與 `CartNotifier`

**Files:**
- Create: `lib/shared/models/cart_state.dart`
- Create: `lib/shared/providers/cart_provider.dart`
- Create: `test/shared/providers/cart_provider_test.dart`

**Interfaces:**
- Consumes: `CartItem` (Task 3)、`Coupon` (Task 2)、`CartSummary` (Task 4)
- Produces:
  - `class CartState { const CartState({List<CartItem> items = const [], Coupon? appliedCoupon}); CartState copyWith({List<CartItem>? items, Coupon? appliedCoupon, bool clearCoupon = false}); }`
  - `class CartNotifier extends Notifier<CartState>` —— 方法 `bool add(CartItem)`、`void setQuantity(int, int)`、`void increase(int)`、`void decrease(int)`、`void remove(int)`、`void clear()`、`void removeSelected()`、`void toggleSelected(int)`、`void setAllSelected(bool)`、`void applyCoupon(Coupon)`、`void removeCoupon()`
  - `final cartProvider = NotifierProvider<CartNotifier, CartState>(...)`（**無** autoDispose）
  - `final cartSummaryProvider = Provider<CartSummary>(...)`
  - `final cartItemCountProvider = Provider<int>(...)`

- [ ] **Step 1: 實作 `CartState`**

新增 `lib/shared/models/cart_state.dart`：

```dart
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 購物車狀態。
///
/// 只存在記憶體，App 重啟即清空 —— 這是規格明確的決定，不是疏漏。
///
/// 形狀比照 `ProductQuery`：狀態類別給預設值以表達「初始狀態」，
/// 刻意不寫 `fromJson` / `toJson`（沒有 JSON 對應，寫了就是死碼），
/// 也不寫 `==`（不當 family key，沒有值比較的需求）。
class CartState {
  final List<CartItem> items;

  /// 已套用的優惠券；`null` 代表沒有套用。
  ///
  /// **券是否生效不看這裡** —— 門檻可能因為使用者調整勾選而不再滿足，
  /// 那時券仍留在這裡，但 `CartSummary.couponDiscount` 會是 0。
  final Coupon? appliedCoupon;

  const CartState({this.items = const [], this.appliedCoupon});

  /// [clearCoupon] 為真時把券清成 `null`。
  ///
  /// `?? this.appliedCoupon` 的寫法無法表達「設回 null」（傳 null 會被當成不修改），
  /// 所以需要這個旗標 —— 專案既有作法見 `ProductQuery.clearCategorySlug`。
  CartState copyWith({
    List<CartItem>? items,
    Coupon? appliedCoupon,
    bool clearCoupon = false,
  }) {
    return CartState(
      items: items ?? this.items,
      appliedCoupon:
          clearCoupon ? null : (appliedCoupon ?? this.appliedCoupon),
    );
  }
}
```

- [ ] **Step 2: 寫失敗的 provider 測試**

新增 `test/shared/providers/cart_provider_test.dart`：

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_state.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

import '../../helpers/cart_fixtures.dart';
import '../../helpers/provider_container.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = createContainer();
  });

  CartState cart() => container.read(cartProvider);
  CartNotifier notifier() => container.read(cartProvider.notifier);

  group('初始狀態', () {
    test('是空車且沒有套用券', () {
      expect(cart().items, isEmpty);
      expect(cart().appliedCoupon, isNull);
    });
  });

  group('add', () {
    test('加入新商品', () {
      expect(notifier().add(cartItem(productId: 1)), isTrue);

      expect(cart().items, hasLength(1));
      expect(cart().items.first.quantity, 1);
    });

    test('同商品再加入時累加數量，不新增一列', () {
      notifier().add(cartItem(productId: 1));
      notifier().add(cartItem(productId: 1));

      expect(cart().items, hasLength(1));
      expect(cart().items.first.quantity, 2);
    });

    test('不同商品各自一列', () {
      notifier().add(cartItem(productId: 1));
      notifier().add(cartItem(productId: 2));

      expect(cart().items, hasLength(2));
    });

    test('已達數量上限時回 false 且狀態不變', () {
      notifier().add(cartItem(productId: 1, stockLimit: 1));

      expect(notifier().add(cartItem(productId: 1, stockLimit: 1)), isFalse);
      expect(cart().items.first.quantity, 1);
    });

    test('庫存為 0 的商品拒絕加入', () {
      expect(notifier().add(cartItem(productId: 1, stockLimit: 0)), isFalse);
      expect(cart().items, isEmpty);
    });
  });

  group('數量控制', () {
    setUp(() => notifier().add(cartItem(productId: 1, stockLimit: 3)));

    test('increase 加一', () {
      notifier().increase(1);

      expect(cart().items.first.quantity, 2);
    });

    test('increase 到上限後不再增加', () {
      notifier().setQuantity(1, 3);
      notifier().increase(1);

      expect(cart().items.first.quantity, 3);
    });

    test('decrease 減一', () {
      notifier().setQuantity(1, 2);
      notifier().decrease(1);

      expect(cart().items.first.quantity, 1);
    });

    test('decrease 在數量為 1 時不動作，也不移除', () {
      notifier().decrease(1);

      expect(cart().items.first.quantity, 1);
      expect(cart().items, hasLength(1));
    });

    test('setQuantity 超過上限時夾到上限', () {
      notifier().setQuantity(1, 999);

      expect(cart().items.first.quantity, 3);
    });

    test('setQuantity 小於 1 時夾到 1', () {
      notifier().setQuantity(1, 0);

      expect(cart().items.first.quantity, 1);
    });

    test('對不存在的商品操作不拋例外', () {
      notifier().setQuantity(999, 5);
      notifier().increase(999);
      notifier().decrease(999);

      expect(cart().items, hasLength(1));
    });
  });

  group('移除與清空', () {
    setUp(() {
      notifier().add(cartItem(productId: 1));
      notifier().add(cartItem(productId: 2, selected: false));
      notifier().applyCoupon(fixedCoupon);
    });

    test('remove 只移除指定商品', () {
      notifier().remove(1);

      expect(cart().items, hasLength(1));
      expect(cart().items.first.productId, 2);
    });

    test('clear 清掉商品與券', () {
      notifier().clear();

      expect(cart().items, isEmpty);
      expect(cart().appliedCoupon, isNull);
    });

    test('removeSelected 只移除勾選項目並清掉券', () {
      notifier().removeSelected();

      expect(cart().items, hasLength(1));
      expect(cart().items.first.productId, 2);
      expect(cart().appliedCoupon, isNull);
    });
  });

  group('勾選', () {
    setUp(() {
      notifier().add(cartItem(productId: 1));
      notifier().add(cartItem(productId: 2));
    });

    test('toggleSelected 只切換指定商品', () {
      notifier().toggleSelected(1);

      expect(cart().items[0].selected, isFalse);
      expect(cart().items[1].selected, isTrue);
    });

    test('setAllSelected 一次改全部', () {
      notifier().setAllSelected(false);

      expect(cart().items.every((e) => e.selected), isFalse);
    });
  });

  group('優惠券', () {
    test('applyCoupon 存入券', () {
      notifier().applyCoupon(fixedCoupon);

      expect(cart().appliedCoupon?.code, 'SAVE100');
    });

    test('applyCoupon 不驗證門檻，未達門檻的券照樣存進去', () {
      notifier().add(cartItem(productId: 1, unitPrice: 10));
      notifier().applyCoupon(fixedCoupon);

      expect(cart().appliedCoupon, isNotNull);
    });

    test('removeCoupon 清掉券但保留商品', () {
      notifier().add(cartItem(productId: 1));
      notifier().applyCoupon(fixedCoupon);
      notifier().removeCoupon();

      expect(cart().appliedCoupon, isNull);
      expect(cart().items, hasLength(1));
    });
  });

  group('cartItemCountProvider', () {
    test('是所有項目的數量加總', () {
      notifier().add(cartItem(productId: 1, quantity: 2));
      notifier().add(cartItem(productId: 2, quantity: 3));

      expect(container.read(cartItemCountProvider), 5);
    });

    test('不受勾選影響 —— 徽章代表車上有幾件', () {
      notifier().add(cartItem(productId: 1, quantity: 2));
      notifier().setAllSelected(false);

      expect(container.read(cartItemCountProvider), 2);
    });

    test('空車時是 0', () {
      expect(container.read(cartItemCountProvider), 0);
    });
  });

  group('cartSummaryProvider', () {
    test('跟著購物車變化重算', () {
      notifier().add(cartItem(productId: 1, unitPrice: 100, quantity: 2));

      expect(container.read(cartSummaryProvider).subtotal, 200);

      notifier().increase(1);

      expect(container.read(cartSummaryProvider).subtotal, 300);
    });

    test('套用券後總計反映折抵', () {
      notifier().add(cartItem(productId: 1, unitPrice: 1200, quantity: 1));
      notifier().applyCoupon(fixedCoupon);

      // 1,200 − 100 折抵 + 60 運費 − 60 免運 = 1,100
      expect(container.read(cartSummaryProvider).total, 1100);
    });
  });
}
```

- [ ] **Step 3: 跑測試確認失敗**

Run: `flutter test test/shared/providers/cart_provider_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../cart_provider.dart'`

- [ ] **Step 4: 實作 `CartNotifier` 與衍生 provider**

新增 `lib/shared/providers/cart_provider.dart`：

```dart
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_state.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 購物車狀態的唯一入口。
///
/// 放在 `shared/` 而不是 `features/cart/`：商品列表頁要顯示徽章件數、
/// 商品詳情頁要加入購物車，兩處都在 product feature，而專案禁止 feature 互相
/// import。依專案規則「一旦有第二個 feature 需要就提升到 shared/」。
///
/// 所有方法都只改狀態、不碰 UI ——「要不要彈確認對話框」「失敗要顯示什麼訊息」
/// 一律由頁面決定。
class CartNotifier extends Notifier<CartState> {
  @override
  CartState build() => const CartState();

  /// 加入商品；同商品累加數量。
  ///
  /// 回傳 `false` 代表沒加成功（庫存為 0，或已達數量上限），
  /// 由呼叫端決定要顯示什麼提示。
  bool add(CartItem item) {
    // 售完商品在詳情頁本來就按不下加入購物車（`ProductDetailActionBar.purchasable`），
    // 這一層防守是為了讓 provider 的單元測試能直接驗到這條邊界。
    if (item.stockLimit <= 0) return false;

    final index = state.items.indexWhere((e) => e.productId == item.productId);

    if (index < 0) {
      state = state.copyWith(items: [...state.items, item]);
      return true;
    }

    final existing = state.items[index];
    if (existing.quantity >= existing.maxQuantity) return false;

    final quantity =
        min(existing.quantity + item.quantity, existing.maxQuantity);

    state = state.copyWith(
      items: _withItemAt(index, existing.copyWith(quantity: quantity)),
    );
    return true;
  }

  /// 直接設定數量，夾在 `1..maxQuantity` 之間。
  void setQuantity(int productId, int quantity) {
    _updateItem(
      productId,
      (item) => item.copyWith(
        quantity: quantity.clamp(1, item.maxQuantity).toInt(),
      ),
    );
  }

  void increase(int productId) {
    _updateItem(
      productId,
      (item) => item.quantity >= item.maxQuantity
          ? item
          : item.copyWith(quantity: item.quantity + 1),
    );
  }

  /// 數量減一。**數量為 1 時不動作** ——
  /// 「減到 0 就移除」這個決定屬於 UI（要先彈確認對話框），
  /// 由頁面在該情況下改呼叫 [remove]。
  void decrease(int productId) {
    _updateItem(
      productId,
      (item) => item.quantity <= 1
          ? item
          : item.copyWith(quantity: item.quantity - 1),
    );
  }

  void remove(int productId) {
    state = state.copyWith(
      items: state.items.where((e) => e.productId != productId).toList(),
    );
  }

  /// 清空購物車，連券一起清掉。
  void clear() {
    state = const CartState();
  }

  /// 移除已勾選的項目並清掉券。確認下單後呼叫。
  ///
  /// **未勾選的商品留在車上** —— 使用者沒結帳的東西不該消失。
  void removeSelected() {
    state = CartState(items: state.items.where((e) => !e.selected).toList());
  }

  void toggleSelected(int productId) {
    _updateItem(productId, (item) => item.copyWith(selected: !item.selected));
  }

  void setAllSelected(bool value) {
    state = state.copyWith(
      items: [for (final e in state.items) e.copyWith(selected: value)],
    );
  }

  /// 套用優惠券。**不驗證門檻** —— 門檻由 `CartSummary` 判斷，
  /// 未達門檻時折抵算 0 並在畫面標示原因，券本身保留。
  void applyCoupon(Coupon coupon) {
    state = state.copyWith(appliedCoupon: coupon);
  }

  void removeCoupon() {
    state = state.copyWith(clearCoupon: true);
  }

  /// 套用 [transform] 到指定商品；找不到就什麼都不做。
  void _updateItem(int productId, CartItem Function(CartItem) transform) {
    final index = state.items.indexWhere((e) => e.productId == productId);
    if (index < 0) return;

    state = state.copyWith(
      items: _withItemAt(index, transform(state.items[index])),
    );
  }

  /// 換掉第 [index] 個項目，回傳全新的清單（欄位是 `final`，不就地修改）。
  List<CartItem> _withItemAt(int index, CartItem item) => [
        for (var i = 0; i < state.items.length; i++)
          if (i == index) item else state.items[i],
      ];
}

/// **刻意不加 `autoDispose`。** 專案其他 provider 都是 autoDispose，
/// 但購物車必須跨頁存活 —— 離開購物車頁回商品列表，車上的東西不能消失。
final cartProvider =
    NotifierProvider<CartNotifier, CartState>(CartNotifier.new);

/// 購物車的金額明細。運費政策用 `CartSummary.from` 的預設值（`standard`）。
final cartSummaryProvider = Provider<CartSummary>((ref) {
  final cart = ref.watch(cartProvider);
  return CartSummary.from(items: cart.items, coupon: cart.appliedCoupon);
});

/// AppBar 徽章用的件數：**所有**項目的數量加總，不看勾選 ——
/// 徽章代表「車上有幾件」，與結帳勾選無關。
final cartItemCountProvider = Provider<int>((ref) {
  final items = ref.watch(cartProvider).items;
  return items.fold<int>(0, (sum, e) => sum + e.quantity);
});
```

- [ ] **Step 5: 跑測試確認全部通過**

Run: `flutter test test/shared/providers/cart_provider_test.dart`
Expected: PASS（26 個測試）

注意：`cartProvider` 沒有 autoDispose，所以測試**不需要** `keepAlive()`。

- [ ] **Step 6: 驗證**

Run: `flutter analyze`
Expected: 0 error

- [ ] **Step 7: 請求同意後 commit**

```bash
git add lib/shared/models/cart_state.dart lib/shared/providers/ test/shared/providers/
git commit -m "feat: 新增購物車狀態 provider"
```

---
## Task 7: `couponApplyProvider` — 券碼驗證協調層

這一層存在的理由很具體：套用券碼要「呼叫 service → 成功寫進購物車 → 失敗顯示訊息」，但**頁面不能直接碰 service**，而 `CartNotifier` 住在 `shared/`、不得反向 import `features/cart/` 的 service。放在 cart feature 的 provider 層，依賴方向就全部正確。

**Files:**
- Create: `lib/features/cart/presentation/providers/coupon_apply_provider.dart`
- Create: `test/features/cart/presentation/providers/coupon_apply_provider_test.dart`

**Interfaces:**
- Consumes: `CouponLocalService` / `couponLocalServiceProvider` (Task 5)、`cartProvider` (Task 6)
- Produces:
  - `class CouponApplyNotifier extends Notifier<String?>` —— 方法 `Future<void> apply(String code)`、`void clearError()`
  - `final couponApplyProvider = NotifierProvider.autoDispose<CouponApplyNotifier, String?>(...)`

- [ ] **Step 1: 寫失敗的測試**

新增 `test/features/cart/presentation/providers/coupon_apply_provider_test.dart`：

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/data/services/coupon_local_service.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/providers/coupon_apply_provider.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/provider_container.dart';

class MockCouponLocalService extends Mock implements CouponLocalService {}

void main() {
  late MockCouponLocalService service;
  late ProviderContainer container;

  setUp(() {
    service = MockCouponLocalService();
    container = createContainer(
      overrides: [couponLocalServiceProvider.overrideWithValue(service)],
    );
    // couponApplyProvider 是 autoDispose，await 期間沒有監聽者會被回收。
    keepAlive(container, couponApplyProvider);
  });

  CouponApplyNotifier notifier() =>
      container.read(couponApplyProvider.notifier);

  String? error() => container.read(couponApplyProvider);

  Coupon? appliedCoupon() => container.read(cartProvider).appliedCoupon;

  group('券碼為空', () {
    test('回報「請輸入優惠券代碼」', () async {
      await notifier().apply('');

      expect(error(), '請輸入優惠券代碼');
    });

    test('只有空白也算空', () async {
      await notifier().apply('   ');

      expect(error(), '請輸入優惠券代碼');
    });

    test('完全不呼叫資料層', () async {
      await notifier().apply('');

      verifyNever(() => service.findByCode(any()));
    });
  });

  group('券碼有效', () {
    setUp(() {
      when(() => service.findByCode(any()))
          .thenAnswer((_) async => const Success(fixedCoupon));
    });

    test('券進入購物車狀態', () async {
      await notifier().apply('SAVE100');

      expect(appliedCoupon()?.code, 'SAVE100');
    });

    test('錯誤訊息清成 null', () async {
      await notifier().apply('SAVE100');

      expect(error(), isNull);
    });

    test('原封不動把使用者輸入交給資料層正規化', () async {
      await notifier().apply('  save100 ');

      verify(() => service.findByCode('  save100 ')).called(1);
    });
  });

  group('券碼無效', () {
    setUp(() {
      when(() => service.findByCode(any())).thenAnswer(
        (_) async => const Failure<Coupon>(message: '無此優惠券代碼'),
      );
    });

    test('錯誤訊息來自資料層', () async {
      await notifier().apply('NOPE');

      expect(error(), '無此優惠券代碼');
    });

    test('券沒有進入購物車', () async {
      await notifier().apply('NOPE');

      expect(appliedCoupon(), isNull);
    });
  });

  group('clearError', () {
    test('把錯誤清成 null', () async {
      await notifier().apply('');
      expect(error(), isNotNull);

      notifier().clearError();

      expect(error(), isNull);
    });
  });
}
```

- [ ] **Step 2: 跑測試確認失敗**

Run: `flutter test test/features/cart/presentation/providers/coupon_apply_provider_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../coupon_apply_provider.dart'`

- [ ] **Step 3: 實作**

新增 `lib/features/cart/presentation/providers/coupon_apply_provider.dart`：

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/data/services/coupon_local_service.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

/// 券碼套用的協調層。狀態是**目前的錯誤訊息**，`null` 代表沒有錯誤。
///
/// 為什麼需要這一層：套用券碼要「查 service → 成功寫進購物車 → 失敗顯示訊息」。
/// 頁面不得直接呼叫 service，而 `CartNotifier` 住在 `shared/`、
/// 不得反向 import 這個 feature 的 service。放在這裡兩個方向都合規。
///
/// 狀態型別刻意是 `String?` 而不是 `Result` —— 規範禁止把 `Result` 暴露給 UI。
class CouponApplyNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  /// 驗證並套用券碼。
  ///
  /// **不驗證使用門檻** —— 門檻由 `CartSummary` 判斷。這裡只確認券碼存在，
  /// 因此「套用」永遠只有一條路徑，不會出現「套用時可用、調整勾選後不可用」
  /// 的雙重規則。
  Future<void> apply(String code) async {
    if (code.trim().isEmpty) {
      state = '請輸入優惠券代碼';
      return;
    }

    // 大小寫與前後空白的正規化是資料層的職責，這裡原封不動傳過去。
    final result = await ref.read(couponLocalServiceProvider).findByCode(code);

    state = result.fold(
      onSuccess: (coupon) {
        ref.read(cartProvider.notifier).applyCoupon(coupon);
        return null;
      },
      onFailure: (message, _) => message,
    );
  }

  /// 清掉錯誤訊息。使用者移除券或重新輸入時呼叫。
  void clearError() {
    state = null;
  }
}

final couponApplyProvider =
    NotifierProvider.autoDispose<CouponApplyNotifier, String?>(
  CouponApplyNotifier.new,
);
```

- [ ] **Step 4: 跑測試確認通過**

Run: `flutter test test/features/cart/presentation/providers/coupon_apply_provider_test.dart`
Expected: PASS（9 個測試）

- [ ] **Step 5: 驗證並請求同意後 commit**

Run: `flutter analyze` → 0 error

```bash
git add lib/features/cart/presentation/providers/ test/features/cart/presentation/providers/
git commit -m "feat: 新增券碼套用協調層"
```

---

## Task 8: `QuantityStepper` 與 `CartLineTile`

**Files:**
- Create: `lib/features/cart/presentation/widgets/quantity_stepper.dart`
- Create: `lib/features/cart/presentation/widgets/cart_line_tile.dart`
- Modify: `test/helpers/page_host.dart`（新增 `hostWidget`）
- Create: `test/features/cart/presentation/widgets/quantity_stepper_test.dart`
- Create: `test/features/cart/presentation/widgets/cart_line_tile_test.dart`

**Interfaces:**
- Consumes: `CartItem` (Task 3)、`formatTwdPrice` / `ProductImage` (Task 1)
- Produces:
  - `class QuantityStepper extends StatelessWidget` —— 建構子 `{required int quantity, required int maxQuantity, required VoidCallback onIncrease, required VoidCallback onDecrease, required VoidCallback onRequestRemove, required VoidCallback onLimitReached, Key? key}`
  - `class CartLineTile extends StatelessWidget` —— 建構子 `{required CartItem item, required VoidCallback onToggleSelected, required VoidCallback onIncrease, required VoidCallback onDecrease, required VoidCallback onRequestRemove, required VoidCallback onLimitReached, Key? key}`
  - `Widget hostWidget(Widget child)` —— `test/helpers/page_host.dart`

- [ ] **Step 1: 加一個不需要 provider 的 widget 測試外框**

在 `test/helpers/page_host.dart` 末尾加上：

```dart
/// 掛一個不依賴任何 provider 的元件。
///
/// 純元件（只接值與 callback）不必為了測試而準備 `ApiClient` 與 `ProviderScope`
/// —— 介面越窄的元件，測試外框就越薄。
Widget hostWidget(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    builder: AppTheme.lockTextScale,
    home: Scaffold(body: child),
  );
}
```

- [ ] **Step 2: 寫 `QuantityStepper` 的失敗測試**

新增 `test/features/cart/presentation/widgets/quantity_stepper_test.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/quantity_stepper.dart';

import '../../../../helpers/page_host.dart';

void main() {
  /// 記錄每個 callback 被呼叫的次數。
  late Map<String, int> calls;

  setUp(() => calls = {});

  Future<void> pumpStepper(
    WidgetTester tester, {
    required int quantity,
    int maxQuantity = 10,
  }) {
    return tester.pumpWidget(
      hostWidget(
        QuantityStepper(
          quantity: quantity,
          maxQuantity: maxQuantity,
          onIncrease: () => calls['increase'] = (calls['increase'] ?? 0) + 1,
          onDecrease: () => calls['decrease'] = (calls['decrease'] ?? 0) + 1,
          onRequestRemove: () => calls['remove'] = (calls['remove'] ?? 0) + 1,
          onLimitReached: () => calls['limit'] = (calls['limit'] ?? 0) + 1,
        ),
      ),
    );
  }

  testWidgets('顯示目前數量', (tester) async {
    await pumpStepper(tester, quantity: 3);

    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('未達上限時按 ＋ 觸發 onIncrease', (tester) async {
    await pumpStepper(tester, quantity: 3, maxQuantity: 10);

    await tester.tap(find.byIcon(Icons.add));

    expect(calls['increase'], 1);
    expect(calls['limit'], isNull);
  });

  testWidgets('已達上限時按 ＋ 改為觸發 onLimitReached', (tester) async {
    await pumpStepper(tester, quantity: 10, maxQuantity: 10);

    await tester.tap(find.byIcon(Icons.add));

    expect(calls['limit'], 1);
    expect(calls['increase'], isNull);
  });

  testWidgets('數量大於 1 時按 − 觸發 onDecrease', (tester) async {
    await pumpStepper(tester, quantity: 2);

    await tester.tap(find.byIcon(Icons.remove));

    expect(calls['decrease'], 1);
    expect(calls['remove'], isNull);
  });

  testWidgets('數量為 1 時按 − 改為請求移除，不會把數量變成 0', (tester) async {
    await pumpStepper(tester, quantity: 1);

    await tester.tap(find.byIcon(Icons.remove));

    expect(calls['remove'], 1);
    expect(calls['decrease'], isNull);
  });
}
```

- [ ] **Step 3: 跑測試確認失敗**

Run: `flutter test test/features/cart/presentation/widgets/quantity_stepper_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../quantity_stepper.dart'`

- [ ] **Step 4: 實作 `QuantityStepper`**

新增 `lib/features/cart/presentation/widgets/quantity_stepper.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 單顆按鈕與數字框的高度。
const double _stepSize = 28;

/// 數量控制：− / 數字 / ＋。
///
/// **不接 `CartItem`**，只接目前數量、上限與四個 callback ——
/// 介面越窄越好單獨測，也不會因為 `CartItem` 加欄位而跟著改。
///
/// 中間的數字純顯示、不可輸入（點開輸入框是額外複雜度，規格已排除）。
///
/// 兩個「看起來不直覺但刻意」的行為：
/// - 數量為 1 時按 − 走 [onRequestRemove]，不是把數量變成 0 ——
///   「移除商品」需要確認對話框，那是頁面的決定。
/// - 已達上限時 ＋ 畫成停用樣式，但仍會呼叫 [onLimitReached]。
///   完全按不動的按鈕不會告訴使用者「為什麼不能按」。
class QuantityStepper extends StatelessWidget {
  final int quantity;
  final int maxQuantity;

  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  /// 數量已是 1 時再按 − 觸發。
  final VoidCallback onRequestRemove;

  /// 數量已達 [maxQuantity] 時按 ＋ 觸發。
  final VoidCallback onLimitReached;

  const QuantityStepper({
    required this.quantity,
    required this.maxQuantity,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRequestRemove,
    required this.onLimitReached,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final canIncrease = quantity < maxQuantity;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(
          icon: Icons.remove,
          dimmed: false,
          onTap: quantity <= 1 ? onRequestRemove : onDecrease,
        ),
        Container(
          width: 40,
          height: _stepSize,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border.symmetric(
              horizontal: BorderSide(color: AppColors.border),
            ),
          ),
          child: Text(
            '$quantity',
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
          ),
        ),
        _StepButton(
          icon: Icons.add,
          dimmed: !canIncrease,
          onTap: canIncrease ? onIncrease : onLimitReached,
        ),
      ],
    );
  }
}

/// 單顆 − / ＋。
///
/// [dimmed] 只控制外觀 —— 按下去仍有回應，由呼叫端決定要做什麼。
class _StepButton extends StatelessWidget {
  final IconData icon;
  final bool dimmed;
  final VoidCallback onTap;

  const _StepButton({
    required this.icon,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: _stepSize,
        height: _stepSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: dimmed ? AppColors.grey100 : AppColors.surface,
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(
          icon,
          size: 16,
          color: dimmed ? AppColors.textDisabled : AppColors.textPrimary,
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: 跑測試確認通過**

Run: `flutter test test/features/cart/presentation/widgets/quantity_stepper_test.dart`
Expected: PASS（5 個測試）

- [ ] **Step 6: 寫 `CartLineTile` 的失敗測試**

新增 `test/features/cart/presentation/widgets/cart_line_tile_test.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_line_tile.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/page_host.dart';

void main() {
  late Map<String, int> calls;

  setUp(() => calls = {});

  Future<void> pumpTile(WidgetTester tester, CartItem item) {
    return tester.pumpWidget(
      hostWidget(
        CartLineTile(
          item: item,
          onToggleSelected: () => calls['toggle'] = (calls['toggle'] ?? 0) + 1,
          onIncrease: () => calls['increase'] = (calls['increase'] ?? 0) + 1,
          onDecrease: () => calls['decrease'] = (calls['decrease'] ?? 0) + 1,
          onRequestRemove: () => calls['remove'] = (calls['remove'] ?? 0) + 1,
          onLimitReached: () => calls['limit'] = (calls['limit'] ?? 0) + 1,
        ),
      ),
    );
  }

  testWidgets('顯示標題、單價與該列小計', (tester) async {
    await pumpTile(
      tester,
      cartItem(title: '洗面乳', unitPrice: 8.94, quantity: 3),
    );

    expect(find.text('洗面乳'), findsOneWidget);
    expect(find.text('NT\$8.94'), findsOneWidget);
    expect(find.text('NT\$26.82'), findsOneWidget);
  });

  testWidgets('有折扣時顯示原價', (tester) async {
    await pumpTile(tester, cartItem(unitPrice: 8.94, originalPrice: 9.99));

    expect(find.text('NT\$9.99'), findsOneWidget);
  });

  testWidgets('沒有折扣時不顯示原價', (tester) async {
    await pumpTile(tester, cartItem(unitPrice: 9.99, originalPrice: 9.99));

    // 單價與列小計都是 NT$9.99（數量 1），所以恰好兩個；沒有第三個原價。
    expect(find.text('NT\$9.99'), findsNWidgets(2));
  });

  testWidgets('勾選框反映勾選狀態', (tester) async {
    await pumpTile(tester, cartItem(selected: false));

    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));

    expect(checkbox.value, isFalse);
  });

  testWidgets('點勾選框回報切換', (tester) async {
    await pumpTile(tester, cartItem(selected: true));

    await tester.tap(find.byType(Checkbox));

    expect(calls['toggle'], 1);
  });

  testWidgets('點垃圾桶回報請求移除', (tester) async {
    await pumpTile(tester, cartItem());

    await tester.tap(find.byIcon(Icons.delete_outline));

    expect(calls['remove'], 1);
  });
}
```

- [ ] **Step 7: 跑測試確認失敗**

Run: `flutter test test/features/cart/presentation/widgets/cart_line_tile_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../cart_line_tile.dart'`

- [ ] **Step 8: 實作 `CartLineTile`**

新增 `lib/features/cart/presentation/widgets/cart_line_tile.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/quantity_stepper.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/product_image.dart';

/// 縮圖邊長。
const double _thumbnailSize = 72;

/// 購物車的一列商品。
///
/// 只回報使用者的**意圖**，不改狀態、不彈對話框、不碰 provider ——
/// 「移除前要不要確認」「達上限要顯示什麼」都由 `CartPage` 決定。
class CartLineTile extends StatelessWidget {
  final CartItem item;

  final VoidCallback onToggleSelected;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  /// 按垃圾桶、或數量已是 1 時再按 − 都走這裡。
  final VoidCallback onRequestRemove;

  final VoidCallback onLimitReached;

  const CartLineTile({
    required this.item,
    required this.onToggleSelected,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRequestRemove,
    required this.onLimitReached,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: item.selected,
              activeColor: AppColors.primary,
              onChanged: (_) => onToggleSelected(),
            ),
            SizedBox(
              width: _thumbnailSize,
              height: _thumbnailSize,
              child: ProductImage(url: item.thumbnail),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _UnitPrice(item: item),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        formatTwdPrice(item.lineTotal),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.priceHighlight,
                        ),
                      ),
                      const Spacer(),
                      QuantityStepper(
                        quantity: item.quantity,
                        maxQuantity: item.maxQuantity,
                        onIncrease: onIncrease,
                        onDecrease: onDecrease,
                        onRequestRemove: onRequestRemove,
                        onLimitReached: onLimitReached,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onRequestRemove,
              tooltip: '移除',
              icon: const Icon(
                Icons.delete_outline,
                size: 20,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 單價，有折扣時在旁邊以刪除線標示原價。
class _UnitPrice extends StatelessWidget {
  final CartItem item;

  const _UnitPrice({required this.item});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          formatTwdPrice(item.unitPrice),
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        if (item.hasDiscount) ...[
          const SizedBox(width: 6),
          Text(
            formatTwdPrice(item.originalPrice),
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textDisabled,
              decoration: TextDecoration.lineThrough,
              decorationColor: AppColors.textDisabled,
            ),
          ),
        ],
      ],
    );
  }
}
```

- [ ] **Step 9: 跑測試確認通過**

Run: `flutter test test/features/cart/presentation/widgets/`
Expected: PASS（11 個測試）

- [ ] **Step 10: 驗證並請求同意後 commit**

Run: `flutter analyze` → 0 error

```bash
git add lib/features/cart/presentation/widgets/ test/features/cart/presentation/widgets/ test/helpers/page_host.dart
git commit -m "feat: 新增購物車項目列與數量控制元件"
```

---

## Task 9: `CartSummaryPanel` 與 `CouponField`

**Files:**
- Create: `lib/features/cart/presentation/widgets/cart_summary_panel.dart`
- Create: `lib/features/cart/presentation/widgets/coupon_field.dart`
- Create: `test/features/cart/presentation/widgets/cart_summary_panel_test.dart`
- Create: `test/features/cart/presentation/widgets/coupon_field_test.dart`

**Interfaces:**
- Consumes: `CartSummary` / `CouponIssue` (Task 4)、`Coupon` (Task 2)、`formatTwdPrice` (Task 1)
- Produces:
  - `class CartSummaryPanel extends StatelessWidget` —— 建構子 `{required CartSummary summary, required Coupon? coupon, Key? key}`
  - `class CouponField extends StatefulWidget` —— 建構子 `{required Coupon? applied, required String? errorMessage, required ValueChanged<String> onApply, required VoidCallback onRemove, Key? key}`

- [ ] **Step 1: 寫 `CartSummaryPanel` 的失敗測試**

新增 `test/features/cart/presentation/widgets/cart_summary_panel_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_summary_panel.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/page_host.dart';

void main() {
  Future<void> pumpPanel(
    WidgetTester tester, {
    required CartSummary summary,
    Coupon? coupon,
  }) {
    return tester.pumpWidget(
      hostWidget(CartSummaryPanel(summary: summary, coupon: coupon)),
    );
  }

  testWidgets('顯示小計與勾選件數', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 100, quantity: 3)],
        coupon: null,
      ),
    );

    expect(find.text('小計（勾選 3 件）'), findsOneWidget);
    expect(find.text('NT\$300.00'), findsOneWidget);
  });

  testWidgets('未達免運門檻時不顯示運費折抵列', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 100, quantity: 1)],
        coupon: null,
      ),
    );

    expect(find.text('運費'), findsOneWidget);
    expect(find.text('運費折抵'), findsNothing);
  });

  testWidgets('滿額免運時顯示運費折抵列', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 1000, quantity: 1)],
        coupon: null,
      ),
    );

    expect(find.text('運費折抵'), findsOneWidget);
    expect(find.text('-NT\$60.00'), findsOneWidget);
  });

  testWidgets('沒有套用券時不顯示券列', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 100, quantity: 1)],
        coupon: null,
      ),
    );

    expect(find.textContaining('優惠券'), findsNothing);
  });

  testWidgets('券生效時顯示券碼與折抵金額', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 1200, quantity: 1)],
        coupon: fixedCoupon,
      ),
      coupon: fixedCoupon,
    );

    expect(find.text('優惠券 SAVE100'), findsOneWidget);
    expect(find.text('-NT\$100.00'), findsOneWidget);
  });

  testWidgets('未達券門檻時顯示還差多少', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 940, quantity: 1)],
        coupon: fixedCoupon,
      ),
      coupon: fixedCoupon,
    );

    expect(
      find.text('未達 NT\$1,000.00 門檻，還需 NT\$60.00'),
      findsOneWidget,
    );
  });

  testWidgets('沒有勾選任何商品時提示先勾選', (tester) async {
    await pumpPanel(
      tester,
      summary: CartSummary.from(
        items: [cartItem(unitPrice: 940, quantity: 1, selected: false)],
        coupon: fixedCoupon,
      ),
      coupon: fixedCoupon,
    );

    expect(find.text('請先勾選要結帳的商品'), findsOneWidget);
  });
}
```

- [ ] **Step 2: 跑測試確認失敗**

Run: `flutter test test/features/cart/presentation/widgets/cart_summary_panel_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../cart_summary_panel.dart'`

- [ ] **Step 3: 實作 `CartSummaryPanel`**

新增 `lib/features/cart/presentation/widgets/cart_summary_panel.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';

/// 金額明細。
///
/// 需要 [coupon] 而不只是 [summary]：券的**顯示**要用到券碼與門檻金額，
/// 而 `CartSummary` 只帶計算結果。兩者分工清楚 ——
/// 算錢的不管顯示，顯示的不重算錢。
class CartSummaryPanel extends StatelessWidget {
  final CartSummary summary;
  final Coupon? coupon;

  const CartSummaryPanel({
    required this.summary,
    required this.coupon,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final coupon = this.coupon;

    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          children: [
            _AmountRow(
              label: '小計（勾選 ${summary.selectedQuantity} 件）',
              amount: summary.subtotal,
            ),
            if (coupon != null) ...[
              const SizedBox(height: 8),
              _AmountRow(
                label: '優惠券 ${coupon.code}',
                amount: -summary.couponDiscount,
              ),
              if (summary.couponIssue != null)
                _IssueText(issue: summary.couponIssue!, coupon: coupon, subtotal: summary.subtotal),
            ],
            const SizedBox(height: 8),
            _AmountRow(label: '運費', amount: summary.shippingFee),
            if (summary.shippingDiscount > 0) ...[
              const SizedBox(height: 8),
              _AmountRow(label: '運費折抵', amount: -summary.shippingDiscount),
            ],
            const Divider(height: 24, color: AppColors.divider),
            _AmountRow(label: '總計', amount: summary.total, emphasized: true),
          ],
        ),
      ),
    );
  }
}

/// 一列「標籤 —— 金額」。[amount] 為負時自動顯示成 `-NT$x`（由 `formatTwdPrice` 處理）。
class _AmountRow extends StatelessWidget {
  final String label;
  final double amount;
  final bool emphasized;

  const _AmountRow({
    required this.label,
    required this.amount,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: emphasized ? 15 : 13,
            fontWeight: emphasized ? FontWeight.bold : FontWeight.normal,
            color: emphasized ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          formatTwdPrice(amount),
          style: TextStyle(
            fontSize: emphasized ? 17 : 13,
            fontWeight: emphasized ? FontWeight.bold : FontWeight.normal,
            color:
                emphasized ? AppColors.priceHighlight : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

/// 券已套用卻不生效的原因。
///
/// 「還需多少」在這裡算：它是**顯示用的差額**，不是金額計算的一部分，
/// 所以不該進 `CartSummary`。
class _IssueText extends StatelessWidget {
  final CouponIssue issue;
  final Coupon coupon;
  final double subtotal;

  const _IssueText({
    required this.issue,
    required this.coupon,
    required this.subtotal,
  });

  @override
  Widget build(BuildContext context) {
    final message = switch (issue) {
      CouponIssue.noSelectedItems => '請先勾選要結帳的商品',
      CouponIssue.belowMinSpend =>
        '未達 ${formatTwdPrice(coupon.minSpend)} 門檻，'
            '還需 ${formatTwdPrice(coupon.minSpend - subtotal)}',
    };

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          const Icon(Icons.close, size: 12, color: AppColors.promotion),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12, color: AppColors.promotion),
            ),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: 跑測試確認通過**

Run: `flutter test test/features/cart/presentation/widgets/cart_summary_panel_test.dart`
Expected: PASS（7 個測試）

- [ ] **Step 5: 寫 `CouponField` 的失敗測試**

新增 `test/features/cart/presentation/widgets/coupon_field_test.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/coupon_field.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/page_host.dart';

void main() {
  late List<String> applied;
  late int removeCount;

  setUp(() {
    applied = [];
    removeCount = 0;
  });

  Future<void> pumpField(
    WidgetTester tester, {
    Coupon? coupon,
    String? errorMessage,
  }) {
    return tester.pumpWidget(
      hostWidget(
        CouponField(
          applied: coupon,
          errorMessage: errorMessage,
          onApply: applied.add,
          onRemove: () => removeCount++,
        ),
      ),
    );
  }

  group('尚未套用券', () {
    testWidgets('顯示輸入框與套用鈕', (tester) async {
      await pumpField(tester);

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('套用'), findsOneWidget);
    });

    testWidgets('按套用時回報輸入的券碼', (tester) async {
      await pumpField(tester);

      await tester.enterText(find.byType(TextField), 'SAVE100');
      await tester.tap(find.text('套用'));

      expect(applied, ['SAVE100']);
    });

    testWidgets('有錯誤訊息時顯示出來', (tester) async {
      await pumpField(tester, errorMessage: '無此優惠券代碼');

      expect(find.text('無此優惠券代碼'), findsOneWidget);
    });

    testWidgets('沒有錯誤時不顯示錯誤區塊', (tester) async {
      await pumpField(tester);

      expect(find.textContaining('無此'), findsNothing);
    });
  });

  group('已套用券', () {
    testWidgets('顯示券的說明與移除鈕，不再顯示輸入框', (tester) async {
      await pumpField(tester, coupon: fixedCoupon);

      expect(find.textContaining('SAVE100'), findsOneWidget);
      expect(find.text('滿 NT\$1,000 折 NT\$100'), findsOneWidget);
      expect(find.text('移除'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('按移除時回報', (tester) async {
      await pumpField(tester, coupon: fixedCoupon);

      await tester.tap(find.text('移除'));

      expect(removeCount, 1);
    });
  });
}
```

- [ ] **Step 6: 跑測試確認失敗**

Run: `flutter test test/features/cart/presentation/widgets/coupon_field_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../coupon_field.dart'`

- [ ] **Step 7: 實作 `CouponField`**

新增 `lib/features/cart/presentation/widgets/coupon_field.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 優惠券輸入區。
///
/// 用 `StatefulWidget` 而不是建 provider：`TextEditingController` 是
/// 「單一 Widget 內、離開頁面就沒意義」的短暫狀態，規範明文指定這種情況用
/// `StatefulWidget` + `setState`。
///
/// **不驗證券碼** —— 只把使用者輸入交出去。驗證是 `couponApplyProvider` 的事。
class CouponField extends StatefulWidget {
  /// 已套用的券；`null` 代表還沒套用。
  final Coupon? applied;

  /// 上一次套用失敗的訊息；`null` 代表沒有錯誤。
  final String? errorMessage;

  final ValueChanged<String> onApply;
  final VoidCallback onRemove;

  const CouponField({
    required this.applied,
    required this.errorMessage,
    required this.onApply,
    required this.onRemove,
    super.key,
  });

  @override
  State<CouponField> createState() => _CouponFieldState();
}

class _CouponFieldState extends State<CouponField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final applied = widget.applied;

    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '優惠券',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            if (applied != null)
              _AppliedCoupon(coupon: applied, onRemove: widget.onRemove)
            else
              _Input(
                controller: _controller,
                onApply: () => widget.onApply(_controller.text),
              ),
            if (widget.errorMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                widget.errorMessage!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.promotion,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 券碼輸入框 + 套用鈕。
class _Input extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onApply;

  const _Input({required this.controller, required this.onApply});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              hintText: '輸入優惠券代碼',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => onApply(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: onApply,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: const Text('套用'),
        ),
      ],
    );
  }
}

/// 已套用的券：券碼 + 說明 + 移除鈕。
class _AppliedCoupon extends StatelessWidget {
  final Coupon coupon;
  final VoidCallback onRemove;

  const _AppliedCoupon({required this.coupon, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check_circle, size: 16, color: AppColors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '已套用 ${coupon.code}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                coupon.label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        TextButton(onPressed: onRemove, child: const Text('移除')),
      ],
    );
  }
}
```

- [ ] **Step 8: 跑測試確認通過**

Run: `flutter test test/features/cart/presentation/widgets/coupon_field_test.dart`
Expected: PASS（6 個測試）

- [ ] **Step 9: 驗證並請求同意後 commit**

Run: `flutter analyze` → 0 error

```bash
git add lib/features/cart/presentation/widgets/ test/features/cart/presentation/widgets/
git commit -m "feat: 新增金額明細與優惠券輸入元件"
```

---

## Task 10: `CartCheckoutBar` 與 `CartEmptyView`

**Files:**
- Create: `lib/features/cart/presentation/widgets/cart_checkout_bar.dart`
- Create: `lib/features/cart/presentation/widgets/cart_empty_view.dart`
- Create: `test/features/cart/presentation/widgets/cart_checkout_bar_test.dart`
- Create: `test/features/cart/presentation/widgets/cart_empty_view_test.dart`

**Interfaces:**
- Consumes: `CartSummary` (Task 4)、`formatTwdPrice` (Task 1)
- Produces:
  - `class CartCheckoutBar extends StatelessWidget` —— 建構子 `{required bool allSelected, required CartSummary summary, required ValueChanged<bool> onSelectAllChanged, required VoidCallback? onCheckout, Key? key}`（`onCheckout` 為 `null` 代表停用）
  - `class CartEmptyView extends StatelessWidget` —— 建構子 `{required VoidCallback onBrowse, Key? key}`

- [ ] **Step 1: 寫失敗測試**

新增 `test/features/cart/presentation/widgets/cart_checkout_bar_test.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_checkout_bar.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';

import '../../../../helpers/cart_fixtures.dart';
import '../../../../helpers/page_host.dart';

void main() {
  late List<bool> selectAllCalls;
  late int checkoutCount;

  setUp(() {
    selectAllCalls = [];
    checkoutCount = 0;
  });

  Future<void> pumpBar(
    WidgetTester tester, {
    required List<CartItem> items,
    bool allSelected = true,
    bool checkoutEnabled = true,
  }) {
    final summary = CartSummary.from(items: items, coupon: null);

    return tester.pumpWidget(
      hostWidget(
        CartCheckoutBar(
          allSelected: allSelected,
          summary: summary,
          onSelectAllChanged: selectAllCalls.add,
          onCheckout: checkoutEnabled ? () => checkoutCount++ : null,
        ),
      ),
    );
  }

  testWidgets('顯示總計與勾選件數', (tester) async {
    await pumpBar(tester, items: [cartItem(unitPrice: 1000, quantity: 1)]);

    // 1,000 達免運門檻 → 總計就是 1,000。
    expect(find.text('NT\$1,000.00'), findsOneWidget);
    expect(find.text('去結帳(1)'), findsOneWidget);
  });

  testWidgets('全選勾選框反映狀態', (tester) async {
    await pumpBar(
      tester,
      items: [cartItem()],
      allSelected: false,
    );

    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
  });

  testWidgets('切換全選時回報新值', (tester) async {
    await pumpBar(tester, items: [cartItem()], allSelected: false);

    await tester.tap(find.byType(Checkbox));

    expect(selectAllCalls, [true]);
  });

  testWidgets('可結帳時按下去會觸發', (tester) async {
    await pumpBar(tester, items: [cartItem()]);

    await tester.tap(find.text('去結帳(1)'));

    expect(checkoutCount, 1);
  });

  testWidgets('停用時按下去不會觸發', (tester) async {
    await pumpBar(
      tester,
      items: [cartItem(selected: false)],
      checkoutEnabled: false,
    );

    await tester.tap(find.text('去結帳(0)'));

    expect(checkoutCount, 0);
  });
}
```

新增 `test/features/cart/presentation/widgets/cart_empty_view_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_empty_view.dart';

import '../../../../helpers/page_host.dart';

void main() {
  testWidgets('顯示空車文案與去逛逛按鈕', (tester) async {
    await tester.pumpWidget(hostWidget(CartEmptyView(onBrowse: () {})));

    expect(find.text('購物車是空的'), findsOneWidget);
    expect(find.text('去逛逛'), findsOneWidget);
  });

  testWidgets('按去逛逛時回報', (tester) async {
    var count = 0;

    await tester.pumpWidget(hostWidget(CartEmptyView(onBrowse: () => count++)));
    await tester.tap(find.text('去逛逛'));

    expect(count, 1);
  });
}
```

- [ ] **Step 2: 跑測試確認失敗**

Run: `flutter test test/features/cart/presentation/widgets/cart_checkout_bar_test.dart test/features/cart/presentation/widgets/cart_empty_view_test.dart`
Expected: 兩檔都編譯失敗，`Target of URI doesn't exist`

- [ ] **Step 3: 實作 `CartCheckoutBar`**

新增 `lib/features/cart/presentation/widgets/cart_checkout_bar.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';

/// 操作列本體高度（不含底部安全區）。
const double _barHeight = 52;

/// 購物車底部固定列：全選 + 總計 + 去結帳。
///
/// 內部自己包 `SafeArea(top: false)` —— `bottomNavigationBar` 不會自動吃安全區，
/// 元件自帶正確行為，呼叫端不必記得補（作法與 `ProductDetailActionBar` 一致）。
///
/// [onCheckout] 為 `null` 代表停用（沒有勾選任何商品）。
class CartCheckoutBar extends StatelessWidget {
  final bool allSelected;
  final CartSummary summary;
  final ValueChanged<bool> onSelectAllChanged;
  final VoidCallback? onCheckout;

  const CartCheckoutBar({
    required this.allSelected,
    required this.summary,
    required this.onSelectAllChanged,
    required this.onCheckout,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onCheckout != null;

    return Material(
      color: AppColors.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _barHeight,
          child: Row(
            children: [
              Checkbox(
                value: allSelected,
                activeColor: AppColors.primary,
                onChanged: (value) => onSelectAllChanged(value ?? false),
              ),
              const Text(
                '全選',
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
              ),
              const Spacer(),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    '總計',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    formatTwdPrice(summary.total),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.priceHighlight,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: _barHeight,
                child: Material(
                  color: enabled ? AppColors.primary : AppColors.grey300,
                  child: InkWell(
                    onTap: onCheckout,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Center(
                        child: Text(
                          '去結帳(${summary.selectedQuantity})',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: enabled
                                ? AppColors.white
                                : AppColors.textDisabled,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: 實作 `CartEmptyView`**

新增 `lib/features/cart/presentation/widgets/cart_empty_view.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 空購物車。
class CartEmptyView extends StatelessWidget {
  /// 導向商品列表。導航目標由頁面決定 —— 元件不知道路由。
  final VoidCallback onBrowse;

  const CartEmptyView({required this.onBrowse, super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.shopping_cart_outlined,
            size: 64,
            color: AppColors.textDisabled,
          ),
          const SizedBox(height: 12),
          const Text(
            '購物車是空的',
            style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: onBrowse,
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('去逛逛'),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 5: 跑測試確認通過**

Run: `flutter test test/features/cart/presentation/widgets/`
Expected: PASS（24 個測試）

- [ ] **Step 6: 驗證並請求同意後 commit**

Run: `flutter analyze` → 0 error

```bash
git add lib/features/cart/presentation/widgets/ test/features/cart/presentation/widgets/
git commit -m "feat: 新增結帳列與空購物車畫面"
```

---

## Task 11: `CartPage`

**Files:**
- Create: `lib/features/cart/presentation/pages/cart_page.dart`
- Modify: `lib/router/router.dart`（只加 `cart` 常數與路由，`orderConfirm` 留給 Task 12）
- Create: `test/features/cart/presentation/pages/cart_page_test.dart`

**Interfaces:**
- Consumes: Task 6 的 `cartProvider` / `cartSummaryProvider`、Task 7 的 `couponApplyProvider`、Task 8–10 的五個元件
- Produces:
  - `class CartPage extends ConsumerWidget` —— `const CartPage({Key? key})`
  - `AppRouter.cart = '/cart'`

- [ ] **Step 1: 加路由常數與註冊**

`lib/router/router.dart` 的 `AppRouter` 內加一行：

```dart
  static const String cart = '/cart';
```

`routes` 陣列末尾加：

```dart
      GoRoute(
        path: AppRouter.cart,
        name: 'Cart',
        builder: (_, _) => const CartPage(),
      ),
```

並在檔案頂端加 import：

```dart
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/pages/cart_page.dart';
```

- [ ] **Step 2: 寫失敗的頁面測試**

新增 `test/features/cart/presentation/pages/cart_page_test.dart`。頁面測試用 `ProviderScope` 直接掛頁面，並先把商品放進 `cartProvider`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_theme.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/pages/cart_page.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_empty_view.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_line_tile.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

import '../../../../helpers/cart_fixtures.dart';

/// 掛購物車頁，並把 [items] 先放進購物車。
///
/// `cartProvider` 不是 autoDispose，也沒有外部依賴，所以不需要 override ——
/// 直接透過 notifier 塞初始資料最貼近真實流程。
Future<ProviderContainer> pumpCartPage(
  WidgetTester tester, {
  List<CartItem> items = const [],
}) async {
  final container = ProviderContainer(retry: (_, _) => null);
  addTearDown(container.dispose);

  for (final item in items) {
    container.read(cartProvider.notifier).add(item);
  }

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        builder: AppTheme.lockTextScale,
        home: const CartPage(),
      ),
    ),
  );
  await tester.pump();

  return container;
}

void main() {
  group('空車', () {
    testWidgets('顯示空車畫面', (tester) async {
      await pumpCartPage(tester);

      expect(find.byType(CartEmptyView), findsOneWidget);
    });

    testWidgets('不顯示清空按鈕', (tester) async {
      await pumpCartPage(tester);

      expect(find.text('清空'), findsNothing);
    });

    testWidgets('不顯示結帳列', (tester) async {
      await pumpCartPage(tester);

      expect(find.textContaining('去結帳'), findsNothing);
    });
  });

  group('有商品', () {
    testWidgets('每個商品一列', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1),
        cartItem(productId: 2),
      ]);

      expect(find.byType(CartLineTile), findsNWidgets(2));
    });

    testWidgets('顯示總計與去結帳', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1000, quantity: 1),
      ]);

      expect(find.text('去結帳(1)'), findsOneWidget);
    });

    testWidgets('取消勾選後總計跟著變', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1000, quantity: 1),
      ]);

      // 第一個 Checkbox 是商品列的（結帳列的全選在它後面）。
      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();

      expect(find.text('去結帳(0)'), findsOneWidget);
    });

    testWidgets('增加數量後件數變多', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1, stockLimit: 10),
      ]);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(find.text('去結帳(2)'), findsOneWidget);
    });
  });

  group('移除確認', () {
    testWidgets('按垃圾桶會先問，取消則不移除', (tester) async {
      await pumpCartPage(tester, items: [cartItem(productId: 1)]);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();

      expect(find.text('要移除這件商品嗎？'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(find.byType(CartLineTile), findsOneWidget);
    });

    testWidgets('確認後商品消失', (tester) async {
      await pumpCartPage(tester, items: [cartItem(productId: 1)]);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('移除'));
      await tester.pumpAndSettle();

      expect(find.byType(CartEmptyView), findsOneWidget);
    });
  });

  group('清空確認', () {
    testWidgets('確認後購物車變空', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1),
        cartItem(productId: 2),
      ]);

      await tester.tap(find.text('清空'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('確定清空'));
      await tester.pumpAndSettle();

      expect(find.byType(CartEmptyView), findsOneWidget);
    });
  });

  group('優惠券', () {
    testWidgets('輸入不存在的券碼顯示錯誤', (tester) async {
      await pumpCartPage(tester, items: [cartItem(productId: 1)]);

      await tester.enterText(find.byType(TextField), 'NOPE');
      await tester.tap(find.text('套用'));
      await tester.pumpAndSettle();

      expect(find.text('無此優惠券代碼'), findsOneWidget);
    });

    testWidgets('輸入有效券碼後顯示已套用', (tester) async {
      await pumpCartPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1200, quantity: 1),
      ]);

      await tester.enterText(find.byType(TextField), 'SAVE100');
      await tester.tap(find.text('套用'));
      await tester.pumpAndSettle();

      expect(find.text('已套用 SAVE100'), findsOneWidget);
      expect(find.text('-NT\$100.00'), findsOneWidget);
    });

    testWidgets('券碼空白時提示先輸入', (tester) async {
      await pumpCartPage(tester, items: [cartItem(productId: 1)]);

      await tester.tap(find.text('套用'));
      await tester.pumpAndSettle();

      expect(find.text('請輸入優惠券代碼'), findsOneWidget);
    });
  });
}
```

- [ ] **Step 3: 跑測試確認失敗**

Run: `flutter test test/features/cart/presentation/pages/cart_page_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../cart_page.dart'`

- [ ] **Step 4: 實作 `CartPage`**

新增 `lib/features/cart/presentation/pages/cart_page.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/providers/coupon_apply_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_checkout_bar.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_empty_view.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_line_tile.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_summary_panel.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/coupon_field.dart';
import 'package:test_flutter_ai_agent_kit/router/router.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

/// 購物車頁。
///
/// 所有「要不要確認」「失敗顯示什麼」的決定都在這一層 ——
/// 子元件只回報意圖、provider 只改狀態，兩邊都不碰對話框與 SnackBar。
class CartPage extends ConsumerWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final summary = ref.watch(cartSummaryProvider);
    final couponError = ref.watch(couponApplyProvider);

    final isEmpty = cart.items.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(
        title: const Text('購物車'),
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.appBarGradientStart,
                AppColors.appBarGradientEnd,
              ],
            ),
          ),
        ),
        actions: [
          // 空車時沒有東西可清，按鈕不該存在。
          if (!isEmpty)
            TextButton(
              onPressed: () => _confirmClear(context, ref),
              child: const Text(
                '清空',
                style: TextStyle(color: AppColors.white),
              ),
            ),
        ],
      ),
      body: isEmpty
          ? CartEmptyView(onBrowse: () => context.go(AppRouter.products))
          : ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                for (final item in cart.items) ...[
                  CartLineTile(
                    item: item,
                    onToggleSelected: () => ref
                        .read(cartProvider.notifier)
                        .toggleSelected(item.productId),
                    onIncrease: () =>
                        ref.read(cartProvider.notifier).increase(item.productId),
                    onDecrease: () =>
                        ref.read(cartProvider.notifier).decrease(item.productId),
                    onRequestRemove: () => _confirmRemove(context, ref, item),
                    onLimitReached: () => _showMessage(context, '已達庫存上限'),
                  ),
                  const Divider(height: 1, color: AppColors.divider),
                ],
                const SizedBox(height: 8),
                CouponField(
                  applied: cart.appliedCoupon,
                  errorMessage: couponError,
                  onApply: (code) =>
                      ref.read(couponApplyProvider.notifier).apply(code),
                  onRemove: () {
                    ref.read(cartProvider.notifier).removeCoupon();
                    ref.read(couponApplyProvider.notifier).clearError();
                  },
                ),
                const SizedBox(height: 8),
                CartSummaryPanel(summary: summary, coupon: cart.appliedCoupon),
              ],
            ),
      bottomNavigationBar: isEmpty
          ? null
          : CartCheckoutBar(
              allSelected: cart.items.every((e) => e.selected),
              summary: summary,
              onSelectAllChanged: (value) =>
                  ref.read(cartProvider.notifier).setAllSelected(value),
              // 沒有勾選任何商品就沒有東西可結帳。
              onCheckout: summary.selectedQuantity == 0
                  ? null
                  : () => context.push(AppRouter.orderConfirm),
            ),
    );
  }

  /// 移除單一商品前先確認 —— 誤觸垃圾桶、或數量減到 1 再按 − 都會走到這裡。
  Future<void> _confirmRemove(
    BuildContext context,
    WidgetRef ref,
    CartItem item,
  ) async {
    final confirmed = await _confirm(
      context,
      title: '要移除這件商品嗎？',
      message: item.title,
      confirmLabel: '移除',
    );

    if (!confirmed) return;

    ref.read(cartProvider.notifier).remove(item.productId);
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirm(
      context,
      title: '要清空購物車嗎？',
      message: '車上的商品與已套用的優惠券都會移除。',
      confirmLabel: '確定清空',
    );

    if (!confirmed) return;

    ref.read(cartProvider.notifier).clear();
    ref.read(couponApplyProvider.notifier).clearError();
  }

  /// 通用確認對話框。使用者從對話框外點掉時回 `false`（不執行）。
  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
```

- [ ] **Step 5: 跑測試**

Run: `flutter test test/features/cart/presentation/pages/cart_page_test.dart`
Expected: PASS（12 個測試）

`AppRouter.orderConfirm` 此時還不存在，先在 `AppRouter` 補上常數（Task 12 才註冊路由與頁面）：

```dart
  static const String orderConfirm = '$cart/confirm';
```

若「取消勾選後總計跟著變」失敗，檢查 `find.byType(Checkbox).first` 抓到的是不是商品列的勾選框 —— 商品列在 `body`、全選在 `bottomNavigationBar`，`.first` 應為前者。

- [ ] **Step 6: 驗證並請求同意後 commit**

Run: `flutter analyze` → 0 error

```bash
git add lib/features/cart/presentation/pages/cart_page.dart lib/router/router.dart test/features/cart/presentation/pages/
git commit -m "feat: 新增購物車頁"
```

---

## Task 12: `OrderConfirmPage`

**Files:**
- Create: `lib/features/cart/presentation/pages/order_confirm_page.dart`
- Modify: `lib/router/router.dart`（註冊 `orderConfirm` 路由）
- Create: `test/features/cart/presentation/pages/order_confirm_page_test.dart`

**Interfaces:**
- Consumes: `cartProvider` / `cartSummaryProvider` (Task 6)、`couponApplyProvider` (Task 7)、`CartSummaryPanel` (Task 9)、`formatTwdPrice` (Task 1)
- Produces: `class OrderConfirmPage extends ConsumerWidget` —— `const OrderConfirmPage({Key? key})`

- [ ] **Step 1: 寫失敗測試**

新增 `test/features/cart/presentation/pages/order_confirm_page_test.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_theme.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/pages/order_confirm_page.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

import '../../../../helpers/cart_fixtures.dart';

/// 掛訂單確認頁。
///
/// 頁面內會 `context.go`，所以必須掛在真的 `GoRouter` 底下 ——
/// 這裡用一個只有兩條路徑的極簡 router，不牽動正式路由設定。
Future<ProviderContainer> pumpConfirmPage(
  WidgetTester tester, {
  List<CartItem> items = const [],
}) async {
  final container = ProviderContainer(retry: (_, _) => null);
  addTearDown(container.dispose);

  for (final item in items) {
    container.read(cartProvider.notifier).add(item);
  }

  final router = GoRouter(
    initialLocation: '/confirm',
    routes: [
      GoRoute(path: '/confirm', builder: (_, _) => const OrderConfirmPage()),
      GoRoute(
        path: '/products',
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('商品列表'))),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        builder: AppTheme.lockTextScale,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();

  return container;
}

void main() {
  group('沒有可結帳的項目', () {
    testWidgets('顯示空狀態而不是空白畫面', (tester) async {
      await pumpConfirmPage(tester);

      expect(find.text('沒有可結帳的商品'), findsOneWidget);
    });

    testWidgets('全部未勾選時也是空狀態', (tester) async {
      await pumpConfirmPage(tester, items: [cartItem(selected: false)]);

      expect(find.text('沒有可結帳的商品'), findsOneWidget);
    });

    testWidgets('不顯示確認下單按鈕', (tester) async {
      await pumpConfirmPage(tester);

      expect(find.text('確認下單'), findsNothing);
    });
  });

  group('有可結帳的項目', () {
    testWidgets('只列出勾選的商品', (tester) async {
      await pumpConfirmPage(tester, items: [
        cartItem(productId: 1, title: '要買的'),
        cartItem(productId: 2, title: '不買的', selected: false),
      ]);

      expect(find.text('要買的'), findsOneWidget);
      expect(find.text('不買的'), findsNothing);
    });

    testWidgets('顯示金額明細與總計', (tester) async {
      await pumpConfirmPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1000, quantity: 1),
      ]);

      expect(find.text('確認下單'), findsOneWidget);
      // 1,000 達免運門檻，總計就是 1,000（明細列與底部各一個）。
      expect(find.text('NT\$1,000.00'), findsNWidgets(2));
    });

    testWidgets('下單後只移除勾選項目，未勾選的留在車上', (tester) async {
      final container = await pumpConfirmPage(tester, items: [
        cartItem(productId: 1),
        cartItem(productId: 2, selected: false),
      ]);

      await tester.tap(find.text('確認下單'));
      await tester.pumpAndSettle();

      final items = container.read(cartProvider).items;

      expect(items, hasLength(1));
      expect(items.first.productId, 2);
    });

    testWidgets('下單後清掉已套用的券', (tester) async {
      final container = await pumpConfirmPage(tester, items: [
        cartItem(productId: 1, unitPrice: 1200, quantity: 1),
      ]);
      container.read(cartProvider.notifier).applyCoupon(fixedCoupon);
      await tester.pump();

      await tester.tap(find.text('確認下單'));
      await tester.pumpAndSettle();

      expect(container.read(cartProvider).appliedCoupon, isNull);
    });

    testWidgets('下單後回到商品列表並提示成功', (tester) async {
      await pumpConfirmPage(tester, items: [cartItem(productId: 1)]);

      await tester.tap(find.text('確認下單'));
      await tester.pump();

      expect(find.text('訂單已送出'), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.text('商品列表'), findsOneWidget);
    });
  });
}
```

- [ ] **Step 2: 跑測試確認失敗**

Run: `flutter test test/features/cart/presentation/pages/order_confirm_page_test.dart`
Expected: 編譯失敗，`Target of URI doesn't exist: '.../order_confirm_page.dart'`

- [ ] **Step 3: 實作 `OrderConfirmPage`**

新增 `lib/features/cart/presentation/pages/order_confirm_page.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/providers/coupon_apply_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_summary_panel.dart';
import 'package:test_flutter_ai_agent_kit/router/router.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/product_image.dart';

/// 底部確認列高度（不含安全區）。
const double _barHeight = 52;

/// 訂單確認頁。唯讀 —— 這裡不能改數量、不能改勾選。
///
/// 沒有結帳後端，「確認下單」的實質行為是把已勾選的項目從購物車移除。
class OrderConfirmPage extends ConsumerWidget {
  const OrderConfirmPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final summary = ref.watch(cartSummaryProvider);

    final items = cart.items.where((e) => e.selected).toList();

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(
        title: const Text('訂單確認'),
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.appBarGradientStart,
                AppColors.appBarGradientEnd,
              ],
            ),
          ),
        ),
      ),
      // 可能被 deep link 直接打開，所以頁面自己處理「沒東西可結帳」，
      // 不靠 router redirect —— 那會讓一條路徑的行為藏在兩個地方。
      body: items.isEmpty
          ? _NoCheckoutItems(onBack: () => context.go(AppRouter.products))
          : ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                for (final item in items) ...[
                  _ConfirmLineTile(item: item),
                  const Divider(height: 1, color: AppColors.divider),
                ],
                const SizedBox(height: 8),
                CartSummaryPanel(summary: summary, coupon: cart.appliedCoupon),
              ],
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : _ConfirmBar(
              total: summary.total,
              onConfirm: () => _placeOrder(context, ref),
            ),
    );
  }

  /// 送出訂單：移除已勾選的項目與券，回商品列表並提示成功。
  ///
  /// **未勾選的商品留在車上** —— 使用者沒結帳的東西不該消失。
  void _placeOrder(BuildContext context, WidgetRef ref) {
    // 先取 messenger：導航之後這個 context 對應的頁面已經被換掉。
    final messenger = ScaffoldMessenger.of(context);

    ref.read(cartProvider.notifier).removeSelected();
    ref.read(couponApplyProvider.notifier).clearError();

    context.go(AppRouter.products);

    messenger.showSnackBar(
      const SnackBar(content: Text('訂單已送出')),
    );
  }
}

/// 唯讀的一列商品。刻意不重用 `CartLineTile` ——
/// 那個元件的存在理由是「可操作」，這裡一個操作都不該有。
class _ConfirmLineTile extends StatelessWidget {
  final CartItem item;

  const _ConfirmLineTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 56, height: 56, child: ProductImage(url: item.thumbnail)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatTwdPrice(item.unitPrice)} × ${item.quantity}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              formatTwdPrice(item.lineTotal),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.priceHighlight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 沒有可結帳項目時的畫面。
class _NoCheckoutItems extends StatelessWidget {
  final VoidCallback onBack;

  const _NoCheckoutItems({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 64,
            color: AppColors.textDisabled,
          ),
          const SizedBox(height: 12),
          const Text(
            '沒有可結帳的商品',
            style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: onBack,
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('回商品列表'),
          ),
        ],
      ),
    );
  }
}

/// 底部：總計 + 確認下單。
class _ConfirmBar extends StatelessWidget {
  final double total;
  final VoidCallback onConfirm;

  const _ConfirmBar({required this.total, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _barHeight,
          child: Row(
            children: [
              const SizedBox(width: 16),
              const Text(
                '總計',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(width: 8),
              Text(
                formatTwdPrice(total),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.priceHighlight,
                ),
              ),
              const Spacer(),
              SizedBox(
                height: _barHeight,
                child: Material(
                  color: AppColors.primary,
                  child: InkWell(
                    onTap: onConfirm,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24),
                      child: Center(
                        child: Text(
                          '確認下單',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: 註冊路由**

`lib/router/router.dart` 的 `routes` 陣列末尾加：

```dart
      GoRoute(
        path: AppRouter.orderConfirm,
        name: 'OrderConfirm',
        builder: (_, _) => const OrderConfirmPage(),
      ),
```

並加 import：

```dart
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/pages/order_confirm_page.dart';
```

- [ ] **Step 5: 跑測試確認通過**

Run: `flutter test test/features/cart/presentation/pages/order_confirm_page_test.dart`
Expected: PASS（8 個測試）

- [ ] **Step 6: 驗證並請求同意後 commit**

Run: `flutter analyze` → 0 error

```bash
git add lib/features/cart/presentation/pages/order_confirm_page.dart lib/router/router.dart test/features/cart/presentation/pages/
git commit -m "feat: 新增訂單確認頁"
```

---

## Task 13: 商品頁的購物車入口

把 product feature 現有的三個假入口接上真的購物車。

**Files:**
- Modify: `lib/features/product/presentation/pages/product_list_page.dart`（AppBar 徽章與導航，移除 `_showCartMessage`）
- Modify: `lib/features/product/presentation/pages/product_detail_page.dart`（`onAddToCart` / `onBuyNow`）
- Create: `test/features/cart/presentation/pages/cart_entry_test.dart`

**Interfaces:**
- Consumes: `cartItemCountProvider` / `cartProvider` (Task 6)、`Product.toCartItem()` (Task 3)、`AppRouter.cart` (Task 11)
- Produces: 無新型別

- [ ] **Step 1: 改商品列表頁的購物車圖示**

刪掉 `_showCartMessage` 整個方法（含 doc comment），在 `build` 內加：

```dart
    // 徽章只看件數，購物車內容變動不會讓整個列表重建。
    final cartCount = ref.watch(cartItemCountProvider);
```

把 `actions` 裡的購物車 `IconButton` 換成：

```dart
            IconButton(
              onPressed: () => context.push(AppRouter.cart),
              tooltip: '購物車',
              icon: Badge.count(
                count: cartCount,
                // 0 件時不該有一個顯示「0」的紅點。
                isLabelVisible: cartCount > 0,
                backgroundColor: AppColors.promotion,
                child: const Icon(Icons.shopping_cart_outlined),
              ),
            ),
```

加 import：

```dart
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';
```

（`go_router` 與 `AppRouter` 這一頁已經 import 過了。）

- [ ] **Step 2: 改商品詳情頁的兩顆按鈕**

把 `bottomNavigationBar` 裡的兩個 callback 換成：

```dart
              onAddToCart: () => _addToCart(context, ref, product),
              onBuyNow: () => _buyNow(context, ref, product),
```

在 `ProductDetailPage` 內加這三個方法（`_showMessage` 已存在，doc comment 需改寫）：

```dart
  /// 加入購物車。
  ///
  /// 售完商品在 `ProductDetailActionBar` 就按不下這顆鈕，所以 `add` 回 `false`
  /// 實際上只會是「已達數量上限」。
  void _addToCart(BuildContext context, WidgetRef ref, Product product) {
    final added = ref.read(cartProvider.notifier).add(product.toCartItem());

    if (!added) {
      _showMessage(context, '已達庫存上限');
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('已加入購物車'),
        action: SnackBarAction(
          label: '查看',
          onPressed: () => context.push(AppRouter.cart),
        ),
      ),
    );
  }

  /// 立即購買：加入購物車後直接進購物車頁。
  void _buyNow(BuildContext context, WidgetRef ref, Product product) {
    if (!ref.read(cartProvider.notifier).add(product.toCartItem())) {
      _showMessage(context, '已達庫存上限');
      return;
    }

    context.push(AppRouter.cart);
  }
```

`_showMessage` 的 doc comment 改成：

```dart
  /// 客服與收藏沒有後端，以 SnackBar 回饋；加入購物車失敗也走這裡。
```

加這些 import：

```dart
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_cart_x.dart';
import 'package:test_flutter_ai_agent_kit/router/router.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';
```

- [ ] **Step 3: 寫入口的端到端測試**

新增 `test/features/cart/presentation/pages/cart_entry_test.dart`。這裡用既有的 `hostApp` —— 它掛整個 App 含正式路由，能驗到「從商品頁走到購物車」的完整路徑：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_line_tile.dart';

import '../../../../helpers/page_host.dart';
import '../../../../helpers/product_fixtures.dart';

void main() {
  testWidgets('初始沒有徽章', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient()));
    await tester.pumpAndSettle();

    // Badge 一直存在，但 0 件時標籤不可見。
    final badge = tester.widget<Badge>(find.byType(Badge));

    expect(badge.isLabelVisible, isFalse);
  });

  testWidgets('點購物車圖示進到購物車頁', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.shopping_cart_outlined));
    await tester.pumpAndSettle();

    expect(find.text('購物車'), findsOneWidget);
    expect(find.text('購物車是空的'), findsOneWidget);
  });

  testWidgets('從詳情頁加入購物車後徽章顯示件數', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient(product: productJson(id: 1))));
    await tester.pumpAndSettle();

    // 進詳情頁。
    await tester.tap(find.text('測試商品').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('加入購物車'));
    await tester.pumpAndSettle();

    expect(find.text('已加入購物車'), findsOneWidget);

    // 回列表看徽章。
    await tester.pageBack();
    await tester.pumpAndSettle();

    final badge = tester.widget<Badge>(find.byType(Badge));

    expect(badge.isLabelVisible, isTrue);
    expect(badge.label, isNotNull);
  });

  testWidgets('加入購物車後購物車頁看得到那件商品', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient(product: productJson(id: 1))));
    await tester.pumpAndSettle();

    await tester.tap(find.text('測試商品').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('加入購物車'));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.shopping_cart_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(CartLineTile), findsOneWidget);
  });

  testWidgets('立即購買直接進購物車頁', (tester) async {
    useMobileSurface(tester);

    await tester.pumpWidget(hostApp(stubApiClient(product: productJson(id: 1))));
    await tester.pumpAndSettle();

    await tester.tap(find.text('測試商品').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('立即購買'));
    await tester.pumpAndSettle();

    expect(find.byType(CartLineTile), findsOneWidget);
  });
}
```

- [ ] **Step 4: 跑測試**

Run: `flutter test test/features/cart/presentation/pages/cart_entry_test.dart`
Expected: PASS（5 個測試）

若「點購物車圖示進到購物車頁」抓到兩個「購物車」文字，是因為 tooltip 也叫「購物車」；改用 `find.widgetWithText(AppBar, '購物車')` 縮小範圍。

- [ ] **Step 5: 全量驗證**

Run: `flutter analyze`
Expected: 0 error

Run: `flutter test`
Expected: 全部通過。既有 product 的頁面測試也必須全綠 —— 若 `product_detail_page_test.dart` 斷言過「已加入購物車」的 SnackBar，它現在多了一個「查看」動作，文字斷言仍成立。

- [ ] **Step 6: 手動跑 App 確認**

Run: `flutter run`

依序確認：

1. 商品列表 AppBar 沒有徽章
2. 進商品詳情 → 加入購物車 → SnackBar 出現且有「查看」
3. 回列表 → 徽章顯示 1
4. 進購物車 → 看到商品、數量 1
5. 按 ＋ 幾次 → 小計與總計跟著變
6. 取消勾選 → 小計歸零、運費消失、去結帳停用
7. 勾回來 → 輸入 `SAVE100` → 若小計未達 1,000 顯示「還需 NT$…」
8. 加數量到小計超過 1,000 → 券生效、運費折抵出現、總計正確
9. 按 − 到 1 再按一次 → 出現移除確認
10. 去結帳 → 訂單確認頁 → 確認下單 → 回列表、SnackBar「訂單已送出」、徽章歸零

- [ ] **Step 7: 請求同意後 commit**

```bash
git add lib/features/product/presentation/pages/ test/features/cart/
git commit -m "feat: 商品頁接上購物車入口"
```

---

## 計畫自我檢查

寫完後對照 spec 逐節檢查的結果：

**Spec 覆蓋率**

| Spec 章節 | 對應 Task |
|---|---|
| 架構決策 / 檔案佈局 | Task 1（搬家）、各 task 建檔位置 |
| 序列化的例外 | Task 3（`CartItem` 不寫）、Task 2（`Coupon` 要寫） |
| `CartItem` / `Product.toCartItem()` | Task 3 |
| `Coupon` / `ShippingPolicy` | Task 2 |
| `CartState` / `CartSummary` | Task 6 / Task 4 |
| 計算規則與全部邊界 | Task 4 |
| 狀態管理（11 個動作 + 2 個衍生 provider） | Task 6 |
| 券驗證分層 + `couponApplyProvider` | Task 5 + Task 7 |
| 假券清單（5 張） | Task 5 |
| 畫面一：購物車 | Task 8、9、10（元件）+ Task 11（組裝） |
| 畫面二：訂單確認 | Task 12 |
| 商品頁入口改動（4 處） | Task 1（`product_price`）+ Task 13（其餘 3 處） |
| 路由 | Task 11（`cart`）+ Task 12（`orderConfirm`） |
| 錯誤與提示訊息（8 條） | Task 5、7、9、11、12、13 |
| 測試清單 | 各 task 的測試步驟 |

**型別一致性**：`add` 回 `bool`、`CartSummary.from` 的三個具名參數、`QuantityStepper` 的六個參數、`CartLineTile` 的六個參數、`CouponField` 的四個參數 —— 在 Interfaces 區塊與實作碼中已逐一對照，名稱一致。

**兩處與 spec 不同、已在計畫中修正的地方**

1. **`QuantityStepper` 多一個 `onLimitReached`。** spec 只寫「＋ 停用並提示已達庫存上限」，但完全停用的按鈕吞掉點擊、提示永遠不會出現。改成「畫成停用樣式但仍回報」，提示才真的到得了使用者。
2. **`AppRouter.orderConfirm` 常數在 Task 11 就要加。** `CartPage` 的「去結帳」需要它，但頁面與路由註冊在 Task 12。常數與註冊拆開，Task 11 才編譯得過。
