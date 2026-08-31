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
