import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 空購物車。
class CartEmptyView extends StatelessWidget {
  /// 導向商品列表。導航目標由頁面決定 —— 元件不知道路由。
  final VoidCallback onBrowse;

  const CartEmptyView({required this.onBrowse, super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.shopping_cart_outlined,
            size: 64,
            color: AppColors.textDisabled,
          ),
          const SizedBox(height: 12),
          const Text(
            '購物車是空的',
            style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: onBrowse,
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('去逛逛'),
          ),
        ],
      ),
    );
  }
}
