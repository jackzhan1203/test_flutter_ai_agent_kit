import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';

/// 庫存狀態標籤，三種狀態各自一種顏色。
///
/// 外框樣式（不是實心底）—— 實心底會跟品牌橘與促銷紅搶視覺重量，
/// 而庫存只是輔助資訊。
class StockStatusBadge extends StatelessWidget {
  final AvailabilityStatus status;

  /// 窄版：字級與內距都縮小，給 Grid 卡用。
  final bool compact;

  const StockStatusBadge({
    required this.status,
    this.compact = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1)
          : const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: _color, width: 0.5),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        _label,
        style: TextStyle(
          fontSize: compact ? 10 : 12,
          color: _color,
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

  /// 庫存不足用促銷紅而非 warning —— warning 與新的品牌橘幾乎同色，
  /// 而「庫存不足」語意上本來就該是急迫的紅。
  Color get _color => switch (status) {
        AvailabilityStatus.inStock => AppColors.success,
        AvailabilityStatus.lowStock => AppColors.promotion,
        AvailabilityStatus.outOfStock => AppColors.error,
        AvailabilityStatus.unknown => AppColors.textSecondary,
      };
}
