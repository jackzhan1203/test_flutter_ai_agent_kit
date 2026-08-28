import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 評分：星形圖示加上分數，可選擇顯示評論數。
///
/// 預設只畫**一顆**星（`showStars: false`）—— Grid 卡寬只有約 148–168px，
/// 五顆星含間距約 70px 會把庫存標籤擠掉；電商的商品卡本身就是「★ 4.8」單星形式。
/// 詳情頁與評論列有空間，才用 `showStars: true` 畫滿五顆。
class ProductRating extends StatelessWidget {
  final double rating;
  final double fontSize;

  /// 是否畫滿五顆星（含半星）。
  final bool showStars;

  /// 評論數；`null` 代表不顯示。
  final int? reviewCount;

  const ProductRating({
    required this.rating,
    this.fontSize = 13,
    this.showStars = false,
    this.reviewCount,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final count = reviewCount;
    final iconSize = fontSize + 3;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showStars)
          ...[
            for (var i = 0; i < 5; i++)
              Icon(_iconAt(i), size: iconSize, color: AppColors.ratingStar),
          ]
        else
          Icon(Icons.star, size: iconSize, color: AppColors.ratingStar),
        const SizedBox(width: 2),
        Text(
          rating.toStringAsFixed(2),
          style: TextStyle(fontSize: fontSize, color: AppColors.textSecondary),
        ),
        if (count != null) ...[
          const SizedBox(width: 6),
          // 窄容器（320 寬的橫式 tile）裡這段是最先該讓位的，
          // 包 Flexible 才不會把右側的庫存標籤擠爆。
          Flexible(
            child: Text(
              '$count 則評價',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// 第 [index] 顆星要用哪個圖示。
  ///
  /// 半星門檻取 0.75 / 0.25 而非 0.5 —— 視覺上更貼近實際填滿的比例。
  IconData _iconAt(int index) {
    final diff = rating - index;
    if (diff >= 0.75) return Icons.star;
    if (diff >= 0.25) return Icons.star_half;
    return Icons.star_border;
  }
}
