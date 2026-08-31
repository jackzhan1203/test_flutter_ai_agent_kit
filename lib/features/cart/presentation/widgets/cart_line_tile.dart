import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/widgets/quantity_stepper.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/cart_item.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/product_image.dart';

/// 縮圖邊長。
const double _thumbnailSize = 72;

/// 購物車的一列商品。
///
/// 只回報使用者的**意圖**，不改狀態、不彈對話框、不碰 provider ——
/// 「移除前要不要確認」「達上限要顯示什麼」都由 `CartPage` 決定。
class CartLineTile extends StatelessWidget {
  final CartItem item;

  final VoidCallback onToggleSelected;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  /// 按垃圾桶、或數量已是 1 時再按 − 都走這裡。
  final VoidCallback onRequestRemove;

  final VoidCallback onLimitReached;

  const CartLineTile({
    required this.item,
    required this.onToggleSelected,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRequestRemove,
    required this.onLimitReached,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: item.selected,
              activeColor: AppColors.primary,
              onChanged: (_) => onToggleSelected(),
            ),
            SizedBox(
              width: _thumbnailSize,
              height: _thumbnailSize,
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
                  const SizedBox(height: 6),
                  _UnitPrice(item: item),
                  const SizedBox(height: 8),
                  // spaceBetween 而不是 Spacer：金額要能吃彈性空間。
                  // 高價商品的列小計（七位數）在窄機上會撐破這一列，
                  // 用 Flexible + FittedBox 讓它等比縮小 ——
                  // 判準與 `ProductPrice` 相同，**價格絕對不能被截斷**。
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatTwdPrice(item.lineTotal),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.priceHighlight,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      QuantityStepper(
                        quantity: item.quantity,
                        maxQuantity: item.maxQuantity,
                        onIncrease: onIncrease,
                        onDecrease: onDecrease,
                        onRequestRemove: onRequestRemove,
                        onLimitReached: onLimitReached,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onRequestRemove,
              tooltip: '移除',
              icon: const Icon(
                Icons.delete_outline,
                size: 20,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 單價，有折扣時在旁邊以刪除線標示原價。
class _UnitPrice extends StatelessWidget {
  final CartItem item;

  const _UnitPrice({required this.item});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          formatTwdPrice(item.unitPrice),
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        if (item.hasDiscount) ...[
          const SizedBox(width: 6),
          Text(
            formatTwdPrice(item.originalPrice),
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textDisabled,
              decoration: TextDecoration.lineThrough,
              decorationColor: AppColors.textDisabled,
            ),
          ),
        ],
      ],
    );
  }
}
