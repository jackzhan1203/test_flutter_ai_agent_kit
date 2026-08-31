import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/coupon.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';

/// 金額明細。
///
/// 需要 [coupon] 而不只是 [summary]：券的**顯示**要用到券碼與門檻金額，
/// 而 `CartSummary` 只帶計算結果。兩者分工清楚 ——
/// 算錢的不管顯示，顯示的不重算錢。
class CartSummaryPanel extends StatelessWidget {
  final CartSummary summary;
  final Coupon? coupon;

  const CartSummaryPanel({
    required this.summary,
    required this.coupon,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final coupon = this.coupon;
    final issue = summary.couponIssue;

    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          children: [
            _AmountRow(
              label: '小計（勾選 ${summary.selectedQuantity} 件）',
              amount: summary.subtotal,
            ),
            if (coupon != null) ...[
              const SizedBox(height: 8),
              _AmountRow(
                label: '優惠券 ${coupon.code}',
                amount: -summary.couponDiscount,
              ),
              if (issue != null)
                _IssueText(
                  issue: issue,
                  coupon: coupon,
                  subtotal: summary.subtotal,
                ),
            ],
            const SizedBox(height: 8),
            _AmountRow(label: '運費', amount: summary.shippingFee),
            if (summary.shippingDiscount > 0) ...[
              const SizedBox(height: 8),
              _AmountRow(label: '運費折抵', amount: -summary.shippingDiscount),
            ],
            const Divider(height: 24, color: AppColors.divider),
            _AmountRow(label: '總計', amount: summary.total, emphasized: true),
          ],
        ),
      ),
    );
  }
}

/// 一列「標籤 —— 金額」。[amount] 為負時自動顯示成 `-NT$x`（由 `formatTwdPrice` 處理）。
class _AmountRow extends StatelessWidget {
  final String label;
  final double amount;
  final bool emphasized;

  const _AmountRow({
    required this.label,
    required this.amount,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: emphasized ? 15 : 13,
            fontWeight: emphasized ? FontWeight.bold : FontWeight.normal,
            color: emphasized ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          formatTwdPrice(amount),
          style: TextStyle(
            fontSize: emphasized ? 17 : 13,
            fontWeight: emphasized ? FontWeight.bold : FontWeight.normal,
            color:
                emphasized ? AppColors.priceHighlight : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

/// 券已套用卻不生效的原因。
///
/// 「還需多少」在這裡算：它是**顯示用的差額**，不是金額計算的一部分，
/// 所以不該進 `CartSummary`。
class _IssueText extends StatelessWidget {
  final CouponIssue issue;
  final Coupon coupon;
  final double subtotal;

  const _IssueText({
    required this.issue,
    required this.coupon,
    required this.subtotal,
  });

  @override
  Widget build(BuildContext context) {
    final message = switch (issue) {
      CouponIssue.noSelectedItems => '請先勾選要結帳的商品',
      CouponIssue.belowMinSpend =>
        '未達 ${formatTwdPrice(coupon.minSpend)} 門檻，'
            '還需 ${formatTwdPrice(coupon.minSpend - subtotal)}',
    };

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          const Icon(Icons.close, size: 12, color: AppColors.promotion),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12, color: AppColors.promotion),
            ),
          ),
        ],
      ),
    );
  }
}
