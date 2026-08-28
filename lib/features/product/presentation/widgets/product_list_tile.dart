import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_discount_badge.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_image.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_price.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_rating.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/stock_status_badge.dart';

/// 單欄（橫式）列表的單一商品項目。點擊行為由外層頁面決定。
///
/// 與 `ProductGridCard` 是同一份資料的兩種版面，由列表頁的切換鈕決定用哪個。
class ProductListTile extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const ProductListTile({
    required this.product,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 100,
                height: 100,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ProductImage(url: product.thumbnail),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: ProductDiscountBadge(
                          discountPercentage: product.discountPercentage,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: _ProductInfo(product: product)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 縮圖右側的文字區塊。
class _ProductInfo extends StatelessWidget {
  final Product product;

  const _ProductInfo({required this.product});

  @override
  Widget build(BuildContext context) {
    final brand = product.brand;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        // 部分商品沒有品牌，此時整行不顯示，避免出現 null。
        if (brand != null) ...[
          const SizedBox(height: 2),
          Text(
            brand,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 6),
        ProductPrice(product: product, fontSize: 17),
        const SizedBox(height: 6),
        Row(
          children: [
            // 用 Expanded 而不是 Spacer：320 寬的螢幕上「評分 + 評論數 + 庫存標籤」
            // 擠不進一行，評分區塊必須可壓縮（評論數會 ellipsis），
            // 否則是 overflow 而不是截斷。
            Expanded(
              // 橫式版面有寬度，這裡放得下評論數。
              child: ProductRating(
                rating: product.rating,
                reviewCount: product.reviews.length,
              ),
            ),
            const SizedBox(width: 8),
            StockStatusBadge(status: product.availabilityStatus),
          ],
        ),
      ],
    );
  }
}
