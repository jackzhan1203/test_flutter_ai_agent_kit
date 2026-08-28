import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 商品圖左下角的促銷標籤。
///
/// **純呈現，不含任何判斷** —— 要放什麼字由呼叫端依真實欄位決定
/// （`hasDiscount` → 折扣中、庫存不足 → 數量有限、高評分 → 高評價）。
/// 不編造「限時搶購」「官方旗艦」這類後端沒有的資訊。
class ProductPromoTag extends StatelessWidget {
  final String label;

  /// 實心底白字（強調）；`false` 為外框樣式（次要）。
  final bool filled;

  const ProductPromoTag({
    required this.label,
    this.filled = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: filled ? AppColors.promotion : AppColors.surface,
        border: Border.all(color: AppColors.promotion, width: 0.5),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w500,
          color: filled ? AppColors.white : AppColors.promotion,
        ),
      ),
    );
  }
}
