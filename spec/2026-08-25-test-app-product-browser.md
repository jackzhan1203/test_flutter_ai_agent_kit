# 商品瀏覽 — 功能規格

## 目標

建立商品瀏覽功能：使用者可瀏覽商品列表、往下捲動載入更多、點進去看單一商品的詳細資訊與評論。

資料來源為公開的 DummyJSON API，不需登入、不需 API key。

## 範圍

**本次要做**

- 商品列表頁（分頁載入、下拉刷新）
- 商品詳情頁（含評論列表）

**本次不做**

- 登入 / 會員
- 購物車 / 收藏
- 搜尋 / 篩選 / 排序
- 圖片快取最佳化

---

## 畫面一：商品列表

每個商品項目顯示：

- 縮圖（左側，正方形）
- 標題（最多兩行，超出以 `…` 表示）
- 品牌
- 價格。若 `discountPercentage > 0`，顯示折扣後價格，並在旁邊以刪除線標示原價
- 評分（星等或數字皆可）
- 庫存狀態標籤，三種狀態需以不同顏色區分，文字顯示繁體中文：
  | API 值 | 顯示 |
  |---|---|
  | `In Stock` | 有貨 |
  | `Low Stock` | 庫存不足 |
  | `Out of Stock` | 已售完 |

行為：

- 首次進入載入前 20 筆
- 捲動接近底部時自動載入下一批 20 筆，直到全部載完；已無更多資料時不再發送請求
- 下拉可重新整理，回到第一頁
- 載入中需有明確的載入指示
- 載入失敗需顯示錯誤訊息與「重試」按鈕
- 點擊項目進入詳情頁

---

## 畫面二：商品詳情

顯示：

- 商品主圖
- 標題、品牌、分類
- 價格與折扣（規則同列表）
- 評分、庫存數量、庫存狀態
- 商品描述
- 尺寸（寬 × 高 × 深）
- 保固資訊、運送資訊、退貨政策
- 標籤（`tags`，以 chip 形式呈現）
- 評論列表，每則顯示：評論者名稱、評分、評論內容、評論日期（顯示格式 `yyyy/MM/dd`）

行為：

- 從列表帶入商品 id
- 詳情資料需**重新向 API 取得單一商品**，不沿用列表已有的資料
- 同樣需有載入中 / 失敗重試
- 查無此商品時顯示「找不到資料」，不得出現技術錯誤訊息

---

## API 規格

Base URL：`https://dummyjson.com`
無需任何驗證標頭。

### 取得商品列表

```
GET /products?limit={每頁筆數}&skip={略過筆數}
```

回應：

```json
{
  "products": [ /* 商品物件陣列 */ ],
  "total": 194,
  "skip": 0,
  "limit": 20
}
```

- `total` 為符合條件的總筆數，用來判斷是否還有下一頁
- **沒有** `state` / `success` / `code` 之類的外層包裝欄位；HTTP 200 即代表成功

### 取得單一商品

```
GET /products/{id}
```

- 成功：回應**直接是商品物件本身**，沒有外層包裝
- 查無資料：HTTP `404`，body 為 `{"message": "Product with id '999' not found"}`

### 商品物件（實際回應節錄，已省略部分欄位）

```json
{
  "id": 1,
  "title": "Essence Mascara Lash Princess",
  "description": "The Essence Mascara Lash Princess is a popular mascara...",
  "category": "beauty",
  "price": 9.99,
  "discountPercentage": 10.48,
  "rating": 2.56,
  "stock": 99,
  "tags": ["beauty", "mascara"],
  "brand": "Essence",
  "weight": 4,
  "dimensions": { "width": 15.14, "height": 13.08, "depth": 22.99 },
  "warrantyInformation": "1 week warranty",
  "shippingInformation": "Ships in 3-5 business days",
  "availabilityStatus": "In Stock",
  "returnPolicy": "No return policy",
  "reviews": [
    {
      "rating": 3,
      "comment": "Would not recommend!",
      "date": "2025-04-30T09:41:02.053Z",
      "reviewerName": "Eleanor Collins",
      "reviewerEmail": "eleanor.collins@x.dummyjson.com"
    }
  ],
  "meta": {
    "createdAt": "2025-04-30T09:41:02.053Z",
    "updatedAt": "2025-04-30T09:41:02.053Z",
    "barcode": "5784719087687"
  },
  "images": ["https://cdn.dummyjson.com/product-images/beauty/essence-mascara-lash-princess/1.webp"],
  "thumbnail": "https://cdn.dummyjson.com/product-images/beauty/essence-mascara-lash-princess/thumbnail.webp"
}
```

欄位補充：

| 欄位 | 說明 |
|---|---|
| `id` | 整數 |
| `price` / `discountPercentage` / `rating` | 小數 |
| `stock` / `weight` | 整數 |
| `availabilityStatus` | 僅三種值：`In Stock`、`Low Stock`、`Out of Stock` |
| `date` / `createdAt` / `updatedAt` | ISO 8601 字串（含毫秒與 `Z`） |
| `brand` | **部分商品沒有這個欄位** |
| `reviews` | 陣列，每筆結構如上 |
| `dimensions` / `meta` | 巢狀物件 |

---

## 錯誤處理需求

- 所有顯示給使用者的訊息一律繁體中文；不得出現英文技術訊息、URL、例外類別名或 stack trace
- 網路中斷、連線逾時、404、5xx 各自要有合理且可區分的中文訊息
- 任何錯誤狀態，使用者都要有辦法重試

---

## 驗收標準

以下皆為使用者可直接觀察到的行為：

- [ ] 開啟列表頁，看得到商品，每項含縮圖、標題、品牌、價格、評分、庫存狀態標籤
- [ ] 有折扣的商品，同時看得到折扣後價格與加刪除線的原價
- [ ] 三種庫存狀態各自顯示正確的繁體中文與不同顏色
- [ ] 捲動到底會自動載入更多，且不會重複載入同一批
- [ ] 全部 194 筆載完後，繼續捲動不再發送請求
- [ ] 下拉刷新後回到第一頁，且資料正確
- [ ] 關掉網路重開 App，列表顯示中文錯誤訊息與「重試」按鈕；恢復網路後按重試可正常載入
- [ ] 點任一商品進入詳情，資料與列表相符，且評論日期顯示為 `yyyy/MM/dd`
- [ ] 沒有 `brand` 的商品，列表與詳情都不會崩潰或顯示 `null`
- [ ] `flutter analyze` 無 warning / error
