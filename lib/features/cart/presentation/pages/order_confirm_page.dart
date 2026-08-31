import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/providers/coupon_apply_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/cart_summary_panel.dart';
import 'package:test_flutter_ai_agent_kit/router/router.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/product_image.dart';

/// 底部確認列高度（不含安全區）。
const double _barHeight = 52;

/// 訂單確認頁。唯讀 —— 這裡不能改數量、不能改勾選。
///
/// 沒有結帳後端，「確認下單」的實質行為是把已勾選的項目從購物車移除。
class OrderConfirmPage extends ConsumerWidget {
  const OrderConfirmPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final summary = ref.watch(cartSummaryProvider);

    final items = cart.items.where((e) => e.selected).toList();

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(
        title: const Text('訂單確認'),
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
      ),
      // 可能被 deep link 直接打開，所以頁面自己處理「沒東西可結帳」，
      // 不靠 router redirect —— 那會讓一條路徑的行為藏在兩個地方。
      body: items.isEmpty
          ? _NoCheckoutItems(onBack: () => context.go(AppRouter.products))
          : ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                for (final item in items) ...[
                  _ConfirmLineTile(item: item),
                  const Divider(height: 1, color: AppColors.divider),
                ],
                const SizedBox(height: 8),
                CartSummaryPanel(summary: summary, coupon: cart.appliedCoupon),
              ],
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : _ConfirmBar(
              total: summary.total,
              onConfirm: () => _placeOrder(context, ref),
            ),
    );
  }

  /// 送出訂單：移除已勾選的項目與券，回商品列表並提示成功。
  ///
  /// **未勾選的商品留在車上** —— 使用者沒結帳的東西不該消失。
  void _placeOrder(BuildContext context, WidgetRef ref) {
    // 先取 messenger：導航之後這個 context 對應的頁面已經被換掉。
    final messenger = ScaffoldMessenger.of(context);

    ref.read(cartProvider.notifier).removeSelected();
    ref.read(couponApplyProvider.notifier).clearError();

    context.go(AppRouter.products);

    messenger.showSnackBar(
      const SnackBar(content: Text('訂單已送出')),
    );
  }
}

/// 唯讀的一列商品。刻意不重用 `CartLineTile` ——
/// 那個元件的存在理由是「可操作」，這裡一個操作都不該有。
class _ConfirmLineTile extends StatelessWidget {
  final CartItem item;

  const _ConfirmLineTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: ProductImage(url: item.thumbnail),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatTwdPrice(item.unitPrice)} × ${item.quantity}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              formatTwdPrice(item.lineTotal),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.priceHighlight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 沒有可結帳項目時的畫面。
class _NoCheckoutItems extends StatelessWidget {
  final VoidCallback onBack;

  const _NoCheckoutItems({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 64,
            color: AppColors.textDisabled,
          ),
          const SizedBox(height: 12),
          const Text(
            '沒有可結帳的商品',
            style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: onBack,
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('回商品列表'),
          ),
        ],
      ),
    );
  }
}

/// 底部：總計 + 確認下單。
class _ConfirmBar extends StatelessWidget {
  final double total;
  final VoidCallback onConfirm;

  const _ConfirmBar({required this.total, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _barHeight,
          child: Row(
            children: [
              const SizedBox(width: 16),
              const Text(
                '總計',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(width: 8),
              Text(
                formatTwdPrice(total),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.priceHighlight,
                ),
              ),
              const Spacer(),
              SizedBox(
                height: _barHeight,
                child: Material(
                  color: AppColors.primary,
                  child: InkWell(
                    onTap: onConfirm,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24),
                      child: Center(
                        child: Text(
                          '確認下單',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
