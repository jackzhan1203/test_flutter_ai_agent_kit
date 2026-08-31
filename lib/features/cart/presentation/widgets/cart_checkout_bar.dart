import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_summary.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';

/// 操作列本體高度（不含底部安全區）。
const double _barHeight = 52;

/// 購物車底部固定列：全選 + 總計 + 去結帳。
///
/// 內部自己包 `SafeArea(top: false)` —— `bottomNavigationBar` 不會自動吃安全區，
/// 元件自帶正確行為，呼叫端不必記得補（作法與 `ProductDetailActionBar` 一致）。
///
/// [onCheckout] 為 `null` 代表停用（沒有勾選任何商品）。
class CartCheckoutBar extends StatelessWidget {
  final bool allSelected;
  final CartSummary summary;
  final ValueChanged<bool> onSelectAllChanged;
  final VoidCallback? onCheckout;

  const CartCheckoutBar({
    required this.allSelected,
    required this.summary,
    required this.onSelectAllChanged,
    required this.onCheckout,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onCheckout != null;

    return Material(
      color: AppColors.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _barHeight,
          child: Row(
            children: [
              Checkbox(
                value: allSelected,
                activeColor: AppColors.primary,
                onChanged: (value) => onSelectAllChanged(value ?? false),
              ),
              const Text(
                '全選',
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
              ),
              const Spacer(),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    '總計',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    formatTwdPrice(summary.total),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.priceHighlight,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: _barHeight,
                child: Material(
                  color: enabled ? AppColors.primary : AppColors.grey300,
                  child: InkWell(
                    onTap: onCheckout,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Center(
                        child: Text(
                          '去結帳(${summary.selectedQuantity})',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: enabled
                                ? AppColors.white
                                : AppColors.textDisabled,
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
