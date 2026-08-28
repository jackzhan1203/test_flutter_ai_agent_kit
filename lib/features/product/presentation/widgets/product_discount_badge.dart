import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 商品圖右上角的折扣角標，例如「-10%」。
///
/// 只接一個 `double` 而不是整個 `Product` —— 介面越窄越好測、越好重用。
class ProductDiscountBadge extends StatelessWidget {
  final double discountPercentage;

  const ProductDiscountBadge({
    required this.discountPercentage,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final percent = discountPercentage.round();

    // 折扣不到 0.5% 時四捨五入會變成 0，不能顯示「-0%」。
    if (percent <= 0) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: const BoxDecoration(
        color: AppColors.discountBadgeBackground,
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(4)),
      ),
      child: Text(
        '-$percent%',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: AppColors.discountBadgeText,
        ),
      ),
    );
  }
}
