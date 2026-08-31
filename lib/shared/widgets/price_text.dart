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
