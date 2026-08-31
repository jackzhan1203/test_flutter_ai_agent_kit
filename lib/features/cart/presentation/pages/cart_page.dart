import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/providers/coupon_apply_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_checkout_bar.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_empty_view.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_line_tile.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_summary_panel.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/coupon_field.dart';
import 'package:test_flutter_ai_agent_kit/router/router.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';

/// 購物車頁。
///
/// 所有「要不要確認」「失敗顯示什麼」的決定都在這一層 ——
/// 子元件只回報意圖、provider 只改狀態，兩邊都不碰對話框與 SnackBar。
class CartPage extends ConsumerWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final summary = ref.watch(cartSummaryProvider);
    final couponError = ref.watch(couponApplyProvider);

    final isEmpty = cart.items.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(
        title: const Text('購物車'),
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.appBarGradientStart,
                AppColors.appBarGradientEnd,
              ],
            ),
          ),
        ),
        actions: [
          // 空車時沒有東西可清，按鈕不該存在。
          if (!isEmpty)
            TextButton(
              onPressed: () => _confirmClear(context, ref),
              child: const Text(
                '清空',
                style: TextStyle(color: AppColors.white),
              ),
            ),
        ],
      ),
      body: isEmpty
          ? CartEmptyView(onBrowse: () => context.go(AppRouter.products))
          : ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                for (final item in cart.items) ...[
                  CartLineTile(
                    item: item,
                    onToggleSelected: () => ref
                        .read(cartProvider.notifier)
                        .toggleSelected(item.productId),
                    onIncrease: () =>
                        ref.read(cartProvider.notifier).increase(item.productId),
                    onDecrease: () =>
                        ref.read(cartProvider.notifier).decrease(item.productId),
                    onRequestRemove: () => _confirmRemove(context, ref, item),
                    onLimitReached: () => _showMessage(context, '已達庫存上限'),
                  ),
                  const Divider(height: 1, color: AppColors.divider),
                ],
                const SizedBox(height: 8),
                CouponField(
                  applied: cart.appliedCoupon,
                  errorMessage: couponError,
                  onApply: (code) =>
                      ref.read(couponApplyProvider.notifier).apply(code),
                  onRemove: () {
                    ref.read(cartProvider.notifier).removeCoupon();
                    ref.read(couponApplyProvider.notifier).clearError();
                  },
                ),
                const SizedBox(height: 8),
                CartSummaryPanel(summary: summary, coupon: cart.appliedCoupon),
              ],
            ),
      bottomNavigationBar: isEmpty
          ? null
          : CartCheckoutBar(
              allSelected: cart.items.every((e) => e.selected),
              summary: summary,
              onSelectAllChanged: (value) =>
                  ref.read(cartProvider.notifier).setAllSelected(value),
              // 沒有勾選任何商品就沒有東西可結帳。
              onCheckout: summary.selectedQuantity == 0
                  ? null
                  : () => context.push(AppRouter.orderConfirm),
            ),
    );
  }

  /// 移除單一商品前先確認 —— 誤觸垃圾桶、或數量減到 1 再按 − 都會走到這裡。
  Future<void> _confirmRemove(
    BuildContext context,
    WidgetRef ref,
    CartItem item,
  ) async {
    final confirmed = await _confirm(
      context,
      title: '要移除這件商品嗎？',
      message: item.title,
      confirmLabel: '移除',
    );

    if (!confirmed) return;

    ref.read(cartProvider.notifier).remove(item.productId);
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirm(
      context,
      title: '要清空購物車嗎？',
      message: '車上的商品與已套用的優惠券都會移除。',
      confirmLabel: '確定清空',
    );

    if (!confirmed) return;

    ref.read(cartProvider.notifier).clear();
    ref.read(couponApplyProvider.notifier).clearError();
  }

  /// 通用確認對話框。使用者從對話框外點掉時回 `false`（不執行）。
  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
