import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 操作列本體高度（不含底部安全區）。
const double _barHeight = 52;

/// 詳情頁底部固定操作列：客服／收藏／加入購物車／立即購買。
///
/// **不接 `Product`**，只接一個 [purchasable] 與四個 callback ——
/// 介面越窄，這個元件越好單獨測、越不需要跟著商品欄位改。
///
/// 內部自己包 `SafeArea(top: false)`：`bottomNavigationBar` 不會自動吃安全區，
/// 元件自帶正確行為，呼叫端不必記得補。
class ProductDetailActionBar extends StatelessWidget {
  /// 是否可購買。售完時兩顆主按鈕變灰且不可按。
  final bool purchasable;

  final VoidCallback onServiceTap;
  final VoidCallback onFavoriteTap;
  final VoidCallback onAddToCart;
  final VoidCallback onBuyNow;

  const ProductDetailActionBar({
    required this.purchasable,
    required this.onServiceTap,
    required this.onFavoriteTap,
    required this.onAddToCart,
    required this.onBuyNow,
    super.key,
  });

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
              _IconAction(
                icon: Icons.headset_mic_outlined,
                label: '客服',
                onTap: onServiceTap,
              ),
              _IconAction(
                icon: Icons.favorite_border,
                label: '收藏',
                onTap: onFavoriteTap,
              ),
              const VerticalDivider(width: 1, indent: 8, endIndent: 8),
              Expanded(
                child: _MainAction(
                  label: '加入購物車',
                  background: AppColors.primarySoft,
                  foreground: AppColors.primary,
                  onTap: purchasable ? onAddToCart : null,
                ),
              ),
              Expanded(
                child: _MainAction(
                  label: purchasable ? '立即購買' : '已售完',
                  background: AppColors.primary,
                  foreground: AppColors.white,
                  onTap: purchasable ? onBuyNow : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 左側的圖示按鈕，固定 52 寬。
class _IconAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _IconAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: _barHeight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: AppColors.textSecondary),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 右側的主要按鈕。[onTap] 為 `null` 代表停用（售完）。
class _MainAction extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;

  const _MainAction({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;

    return Material(
      color: enabled ? background : AppColors.grey300,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: enabled ? foreground : AppColors.textDisabled,
            ),
          ),
        ),
      ),
    );
  }
}
