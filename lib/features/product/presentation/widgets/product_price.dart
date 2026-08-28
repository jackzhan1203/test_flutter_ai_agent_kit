import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';

/// 把金額格式化成「NT$ + 千分位 + 兩位小數」，例如 `NT$1,299.00`。
///
/// 頂層函式而非 [ProductPrice] 的私有方法 —— 詳情頁的橘底促銷區有自己的版面
/// （白字、疊 NT$ 小字級與刪除線），共用的是**格式規則**不是版面。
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

/// 價格。有折扣時顯示折扣後價格，並在旁邊以刪除線標示原價。
class ProductPrice extends StatelessWidget {
  final Product product;
  final double fontSize;

  /// 是否顯示加刪除線的原價。Grid 卡太窄時可關掉，只留售價。
  final bool showOriginalPrice;

  const ProductPrice({
    required this.product,
    this.fontSize = 16,
    this.showOriginalPrice = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // 外層包 FittedBox 而不是讓文字 ellipsis —— **價格絕對不能被截斷**，
    // 「NT$1,10…」比縮小字級有害得多。七位數的價格（家電、筆電）在 148 寬的
    // Grid 卡裡放不下，此時整列等比縮小，一般價格則完全不受影響（縮放為 1）。
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      // 用 Row 而不是 Wrap：Wrap 在窄的 Grid 卡裡會換行，撐破卡片的固定文字區高度。
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            formatTwdPrice(product.discountedPrice),
            maxLines: 1,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
              color: AppColors.priceHighlight,
            ),
          ),
          if (showOriginalPrice && product.hasDiscount) ...[
            const SizedBox(width: 6),
            Text(
              formatTwdPrice(product.price),
              maxLines: 1,
              style: TextStyle(
                fontSize: fontSize - 4,
                color: AppColors.textSecondary,
                decoration: TextDecoration.lineThrough,
                decorationColor: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
