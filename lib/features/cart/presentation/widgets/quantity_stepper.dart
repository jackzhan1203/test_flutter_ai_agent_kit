import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 單顆按鈕與數字框的高度。
const double _stepSize = 28;

/// 數量控制：− / 數字 / ＋。
///
/// **不接 `CartItem`**，只接目前數量、上限與四個 callback ——
/// 介面越窄越好單獨測，也不會因為 `CartItem` 加欄位而跟著改。
///
/// 中間的數字純顯示、不可輸入（點開輸入框是額外複雜度，規格已排除）。
///
/// 兩個「看起來不直覺但刻意」的行為：
/// - 數量為 1 時按 − 走 [onRequestRemove]，不是把數量變成 0 ——
///   「移除商品」需要確認對話框，那是頁面的決定。
/// - 已達上限時 ＋ 畫成停用樣式，但仍會呼叫 [onLimitReached]。
///   完全按不動的按鈕不會告訴使用者「為什麼不能按」。
class QuantityStepper extends StatelessWidget {
  final int quantity;
  final int maxQuantity;

  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  /// 數量已是 1 時再按 − 觸發。
  final VoidCallback onRequestRemove;

  /// 數量已達 [maxQuantity] 時按 ＋ 觸發。
  final VoidCallback onLimitReached;

  const QuantityStepper({
    required this.quantity,
    required this.maxQuantity,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRequestRemove,
    required this.onLimitReached,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final canIncrease = quantity < maxQuantity;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(
          icon: Icons.remove,
          dimmed: false,
          onTap: quantity <= 1 ? onRequestRemove : onDecrease,
        ),
        Container(
          width: 40,
          height: _stepSize,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border.symmetric(
              horizontal: BorderSide(color: AppColors.border),
            ),
          ),
          child: Text(
            '$quantity',
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
          ),
        ),
        _StepButton(
          icon: Icons.add,
          dimmed: !canIncrease,
          onTap: canIncrease ? onIncrease : onLimitReached,
        ),
      ],
    );
  }
}

/// 單顆 − / ＋。
///
/// [dimmed] 只控制外觀 —— 按下去仍有回應，由呼叫端決定要做什麼。
class _StepButton extends StatelessWidget {
  final IconData icon;
  final bool dimmed;
  final VoidCallback onTap;

  const _StepButton({
    required this.icon,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: _stepSize,
        height: _stepSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: dimmed ? AppColors.grey100 : AppColors.surface,
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(
          icon,
          size: 16,
          color: dimmed ? AppColors.textDisabled : AppColors.textPrimary,
        ),
      ),
    );
  }
}
