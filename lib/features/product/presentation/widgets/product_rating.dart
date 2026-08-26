import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 評分：星形圖示加上分數。
class ProductRating extends StatelessWidget {
  final double rating;
  final double fontSize;

  const ProductRating({
    required this.rating,
    this.fontSize = 13,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star, size: fontSize + 3, color: AppColors.ratingStar),
        const SizedBox(width: 2),
        Text(
          rating.toStringAsFixed(2),
          style: TextStyle(fontSize: fontSize, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
