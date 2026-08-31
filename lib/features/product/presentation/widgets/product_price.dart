import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';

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
