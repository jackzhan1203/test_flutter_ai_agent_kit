import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';

/// 價格。有折扣時顯示折扣後價格，並在旁邊以刪除線標示原價。
class ProductPrice extends StatelessWidget {
  final Product product;
  final double fontSize;

  const ProductPrice({
    required this.product,
    this.fontSize = 16,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          _format(product.discountedPrice),
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
        if (product.hasDiscount)
          Text(
            _format(product.price),
            style: TextStyle(
              fontSize: fontSize - 3,
              color: AppColors.textSecondary,
              decoration: TextDecoration.lineThrough,
              decorationColor: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }

  String _format(double value) => '\$${value.toStringAsFixed(2)}';
}
