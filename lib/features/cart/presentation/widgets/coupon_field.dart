import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';

/// 優惠券輸入區。
///
/// 用 `StatefulWidget` 而不是建 provider：`TextEditingController` 是
/// 「單一 Widget 內、離開頁面就沒意義」的短暫狀態，規範明文指定這種情況用
/// `StatefulWidget` + `setState`。
///
/// **不驗證券碼** —— 只把使用者輸入交出去。驗證是 `couponApplyProvider` 的事。
class CouponField extends StatefulWidget {
  /// 已套用的券；`null` 代表還沒套用。
  final Coupon? applied;

  /// 上一次套用失敗的訊息；`null` 代表沒有錯誤。
  final String? errorMessage;

  final ValueChanged<String> onApply;
  final VoidCallback onRemove;

  const CouponField({
    required this.applied,
    required this.errorMessage,
    required this.onApply,
    required this.onRemove,
    super.key,
  });

  @override
  State<CouponField> createState() => _CouponFieldState();
}

class _CouponFieldState extends State<CouponField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final applied = widget.applied;

    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '優惠券',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            if (applied != null)
              _AppliedCoupon(coupon: applied, onRemove: widget.onRemove)
            else
              _Input(
                controller: _controller,
                onApply: () => widget.onApply(_controller.text),
              ),
            if (widget.errorMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                widget.errorMessage!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.promotion,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 券碼輸入框 + 套用鈕。
class _Input extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onApply;

  const _Input({required this.controller, required this.onApply});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              hintText: '輸入優惠券代碼',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => onApply(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: onApply,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: const Text('套用'),
        ),
      ],
    );
  }
}

/// 已套用的券：券碼 + 說明 + 移除鈕。
class _AppliedCoupon extends StatelessWidget {
  final Coupon coupon;
  final VoidCallback onRemove;

  const _AppliedCoupon({required this.coupon, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check_circle, size: 16, color: AppColors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '已套用 ${coupon.code}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                coupon.label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        TextButton(onPressed: onRemove, child: const Text('移除')),
      ],
    );
  }
}
