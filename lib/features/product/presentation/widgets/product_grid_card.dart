import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_discount_badge.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_image.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_price.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_promo_tag.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_rating.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/stock_status_badge.dart';

/// Grid 版面的卡片間距，同時也是整個 Grid 的外圍 padding。
const double kProductGridSpacing = 8;

/// Grid 卡「圖片下方文字區」的固定高度。
///
/// 推導：上下 padding 16 + 標題 2 行 36 + 間距 4 + 售價列 20 + 間距 4
/// + 底行 18 = 98，加 6 緩衝吸收字型 metrics 差異。
///
/// 卡片總高 = 正方形圖片高（等於卡片寬）+ 這個常數，
/// 所以 Grid 用 `mainAxisExtent` 而**不是** `childAspectRatio` ——
/// 比例會讓文字區隨螢幕寬等比縮放，但字級是固定的，窄螢幕必然 overflow。
///
/// 這個固定高度成立的前提是 `AppTheme.lockTextScale` 掛在 `main.dart` 的
/// `MaterialApp.router(builder:)` 上，系統字級不會放大文字。**不要拿掉它。**
const double kProductGridInfoHeight = 104;

/// Grid 版面的單一商品卡。點擊行為由外層頁面決定。
class ProductGridCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const ProductGridCard({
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: _Cover(product: product),
            ),
            SizedBox(
              height: kProductGridInfoHeight,
              child: _Info(product: product),
            ),
          ],
        ),
      ),
    );
  }
}

/// 正方形商品圖，右上角折扣角標、左下角促銷標籤。
class _Cover extends StatelessWidget {
  final Product product;

  const _Cover({required this.product});

  @override
  Widget build(BuildContext context) {
    final promoTag = _promoTagOf(product);

    return Stack(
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
        if (promoTag != null)
          Positioned(left: 4, bottom: 4, child: promoTag),
      ],
    );
  }

  /// 依商品**真實有的欄位**挑一個促銷標籤，同卡最多一個。
  ///
  /// 後端沒有「已售出件數」之類的欄位，所以不做「限時搶購」這種標籤。
  Widget? _promoTagOf(Product product) {
    if (product.hasDiscount) return const ProductPromoTag(label: '折扣中');

    if (product.availabilityStatus == AvailabilityStatus.lowStock) {
      return const ProductPromoTag(label: '數量有限');
    }

    if (product.rating >= 4.5) {
      return const ProductPromoTag(label: '高評價', filled: false);
    }

    return null;
  }
}

/// 圖片下方的固定高度文字區。
class _Info extends StatelessWidget {
  final Product product;

  const _Info({required this.product});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            product.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.35,
              color: AppColors.textPrimary,
            ),
          ),
          // 標題短的時候餘量被 Spacer 吃掉，售價與底行永遠貼齊卡片底部 ——
          // 相鄰卡片的售價落在同一水平線，這是整齊感的來源。
          const Spacer(),
          ProductPrice(product: product, fontSize: 15),
          const SizedBox(height: 4),
          Row(
            children: [
              // Grid 卡不放評論數：後端每個商品固定回 3 則，
              // 每張卡都寫「3 則評價」資訊量為零，還像寫死的假資料。
              ProductRating(rating: product.rating, fontSize: 11),
              const Spacer(),
              StockStatusBadge(
                status: product.availabilityStatus,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
