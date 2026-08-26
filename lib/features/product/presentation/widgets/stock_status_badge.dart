import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';

/// 庫存狀態標籤，三種狀態各自一種顏色。
class StockStatusBadge extends StatelessWidget {
  final AvailabilityStatus status;

  const StockStatusBadge({required this.status, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: _color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        _label,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.white,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  String get _label => switch (status) {
        AvailabilityStatus.inStock => '有貨',
        AvailabilityStatus.lowStock => '庫存不足',
        AvailabilityStatus.outOfStock => '已售完',
        AvailabilityStatus.unknown => '狀態不明',
      };

  Color get _color => switch (status) {
        AvailabilityStatus.inStock => AppColors.success,
        AvailabilityStatus.lowStock => AppColors.warning,
        AvailabilityStatus.outOfStock => AppColors.error,
        AvailabilityStatus.unknown => AppColors.textSecondary,
      };
}
