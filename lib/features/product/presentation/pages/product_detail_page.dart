import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_cart_x.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_detail_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_category_label.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_detail_action_bar.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_discount_badge.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_error_view.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_image_carousel.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_price.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_rating.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_review_tile.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_spec_row.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/stock_status_badge.dart';
import 'package:test_flutter_ai_agent_kit/router/router.dart';
import 'package:test_flutter_ai_agent_kit/shared/providers/cart_provider.dart';
import 'package:test_flutter_ai_agent_kit/shared/widgets/price_text.dart';

/// 標題列由完全透明轉成不透明所需的捲動距離。
const double _appBarFadeDistance = 40;

/// 商品詳情頁。資料一律重新向 API 取得，不沿用列表帶來的資料。
///
/// `Scaffold` 刻意**不掛 `appBar`** —— 沉浸式標題列由 body 內的 `SliverAppBar`
/// 負責，商品圖才頂得到狀態列。底部操作列掛 `bottomNavigationBar` 而不是
/// `Stack`：高度會自動從 body 可用高度扣除，最後一個區塊不會被遮住，
/// 鍵盤與 floating SnackBar 也都由 `Scaffold` 正確處理。
class ProductDetailPage extends ConsumerWidget {
  final int productId;

  const ProductDetailPage({required this.productId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productAsync = ref.watch(productDetailProvider(productId));
    // 只有真的拿到商品時才掛底部操作列 —— 失敗畫面上不該出現「立即購買」。
    final product = productAsync.hasError ? null : productAsync.value;

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      body: productAsync.when(
        loading: () => const _DetailPlaceholder(
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, _) => _DetailPlaceholder(
          child: ProductErrorView(
            error: error,
            onRetry: () => ref.invalidate(productDetailProvider(productId)),
          ),
        ),
        data: (product) => _DetailBody(product: product),
      ),
      bottomNavigationBar: product == null
          ? null
          : ProductDetailActionBar(
              purchasable:
                  product.availabilityStatus != AvailabilityStatus.outOfStock,
              onServiceTap: () => _showMessage(context, '客服功能尚未開放'),
              onFavoriteTap: () => _showMessage(context, '已加入收藏'),
              onAddToCart: () => _addToCart(context, ref, product),
              onBuyNow: () => _buyNow(context, ref, product),
            ),
    );
  }

  /// 加入購物車。
  ///
  /// 售完商品在 `ProductDetailActionBar` 就按不下這顆鈕，所以 `add` 回 `false`
  /// 實際上只會是「已達數量上限」。
  void _addToCart(BuildContext context, WidgetRef ref, Product product) {
    final added = ref.read(cartProvider.notifier).add(product.toCartItem());

    if (!added) {
      _showMessage(context, '已達庫存上限');
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('已加入購物車'),
        action: SnackBarAction(
          label: '查看',
          onPressed: () => context.push(AppRouter.cart),
        ),
      ),
    );
  }

  /// 立即購買：加入購物車後直接進購物車頁。
  void _buyNow(BuildContext context, WidgetRef ref, Product product) {
    if (!ref.read(cartProvider.notifier).add(product.toCartItem())) {
      _showMessage(context, '已達庫存上限');
      return;
    }

    context.push(AppRouter.cart);
  }

  /// 客服與收藏沒有後端，以 SnackBar 回饋；加入購物車失敗也走這裡。
  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

/// 載入中與載入失敗時的外框。
///
/// 沉浸式 AppBar 只存在於 data 分支，這裡必須自備一個一般的橘底標題列 ——
/// 否則載入失敗時使用者會被卡在一個**沒有返回鈕**的白畫面。
class _DetailPlaceholder extends StatelessWidget {
  final Widget child;

  const _DetailPlaceholder({required this.child});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        const SliverAppBar(pinned: true, title: Text('商品詳情')),
        SliverFillRemaining(hasScrollBody: false, child: child),
      ],
    );
  }
}

/// 詳情內容。各區塊都是 sliver，整頁一起捲動。
class _DetailBody extends StatelessWidget {
  final Product product;

  const _DetailBody({required this.product});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        _ImmersiveAppBar(product: product),
        SliverToBoxAdapter(child: _PromotionPriceBlock(product: product)),
        SliverToBoxAdapter(child: _TitleBlock(product: product)),
        SliverToBoxAdapter(child: _ServiceBlock(product: product)),
        SliverToBoxAdapter(child: _DescriptionBlock(product: product)),
        SliverToBoxAdapter(child: _SpecBlock(product: product)),
        if (product.tags.isNotEmpty)
          SliverToBoxAdapter(child: _TagBlock(tags: product.tags)),
        SliverToBoxAdapter(child: _ReviewBlock(product: product)),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }
}

/// 沉浸式標題列：展開時是正方形的商品圖輪播，捲動後才浮出橘底與商品標題。
///
/// 用 `SliverLayoutBuilder` 從 `constraints.scrollOffset` 算收合進度，
/// 因此**不需要 `ScrollController`**，頁面得以維持 `ConsumerWidget`。
class _ImmersiveAppBar extends StatelessWidget {
  final Product product;

  const _ImmersiveAppBar({required this.product});

  @override
  Widget build(BuildContext context) {
    // 正方形圖片，寬度就是高度，頂到瀏海。
    final expandedHeight = MediaQuery.sizeOf(context).width;
    final topInset = MediaQuery.paddingOf(context).top;
    final collapseStart = expandedHeight - kToolbarHeight - topInset;

    // images 為空的商品退回 thumbnail，輪播內部另有一層守衛。
    final images =
        product.images.isNotEmpty ? product.images : [product.thumbnail];

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final progress =
            ((constraints.scrollOffset - collapseStart) / _appBarFadeDistance)
                .clamp(0.0, 1.0);

        return SliverAppBar(
          pinned: true,
          expandedHeight: expandedHeight,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: AppColors.primary.withValues(alpha: progress),
          leading: _OverlayIconButton(
            icon: Icons.arrow_back,
            tooltip: '返回',
            // 標題列轉橘的同時，圖示的半透明黑底同步淡出。
            scrimOpacity: 1 - progress,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          // 浮出的是商品標題而不是「商品詳情」—— 使用者捲到規格區時
          // 最想知道自己在看哪個商品。progress 本身已是連續值，
          // 用 Opacity 就夠，再疊動畫只會拖泥帶水。
          title: Opacity(
            opacity: progress,
            child: Text(
              product.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.pin,
            background: ProductImageCarousel(images: images),
          ),
        );
      },
    );
  }
}

/// 沉浸式標題列上的圖示按鈕。
///
/// 白色圖示坐在半透明黑圓底上，展開時任何底圖都看得見 ——
/// 這是淺色商品圖下可讀性的第一道保險（第二道是輪播頂部的漸層遮罩）。
class _OverlayIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;

  /// 半透明黑底的濃度，0 為完全透明。
  final double scrimOpacity;

  final VoidCallback onPressed;

  const _OverlayIconButton({
    required this.icon,
    required this.tooltip,
    required this.scrimOpacity,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.black.withValues(alpha: 0.4 * scrimOpacity),
        ),
        child: Icon(icon, size: 20, color: AppColors.white),
      ),
    );
  }
}

/// 橘底促銷價格區。與下方標題區不留間隙，兩塊貼合成一個色塊。
///
/// 刻意**不用 [ProductPrice]** —— 這一區是橘底白字、還要疊 NT$ 小字級、
/// 折扣角標與白色半透明刪除線。塞進共用元件就得加布林旗標讓它承擔兩套視覺。
/// 共用的是格式規則（[formatTwdPrice]），不是版面。
class _PromotionPriceBlock extends StatelessWidget {
  final Product product;

  const _PromotionPriceBlock({required this.product});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            AppColors.appBarGradientStart,
            AppColors.appBarGradientEnd,
          ],
        ),
      ),
      // 與 ProductPrice 同樣的道理：價格不截斷，放不下就整列等比縮小。
      // 26px 的七位數價格在 320 寬的螢幕上會超出，縮放才是正解。
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _PromotionPriceText(value: product.discountedPrice),
            if (product.hasDiscount) ...[
              const SizedBox(width: 8),
              Text(
                formatTwdPrice(product.price),
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.priceOnPromotion.withValues(alpha: 0.8),
                  decoration: TextDecoration.lineThrough,
                  decorationColor:
                      AppColors.priceOnPromotion.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(width: 8),
              ProductDiscountBadge(
                discountPercentage: product.discountPercentage,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 售價本體：「NT$」用小字級，數字用大字級。
class _PromotionPriceText extends StatelessWidget {
  final double value;

  const _PromotionPriceText({required this.value});

  @override
  Widget build(BuildContext context) {
    final formatted = formatTwdPrice(value);
    // 幣別符號結束的位置。負數是「-NT$50.00」，切點一樣落在 $ 之後。
    final splitIndex = formatted.indexOf('\$') + 1;

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: formatted.substring(0, splitIndex),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.priceOnPromotion,
            ),
          ),
          TextSpan(
            text: formatted.substring(splitIndex),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppColors.priceOnPromotion,
            ),
          ),
        ],
      ),
    );
  }
}

/// 商品標題、品牌、評分與庫存。
class _TitleBlock extends StatelessWidget {
  final Product product;

  const _TitleBlock({required this.product});

  @override
  Widget build(BuildContext context) {
    return _DetailSection(
      // 與上方橘底促銷區貼合，不留間隙。
      topSpacing: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            product.title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              height: 1.35,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            // 部分商品沒有品牌，以「未提供」代替，不顯示 null。
            '品牌：${product.brand ?? '未提供'}',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          // 用 Wrap 而不是 Row：窄螢幕上「五顆星 + 評論數 + 庫存 + 標籤」
          // 擠不進一行時要能換行，不能 overflow。
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ProductRating(
                rating: product.rating,
                fontSize: 13,
                showStars: true,
                reviewCount: product.reviews.length,
              ),
              Text(
                '庫存 ${product.stock} 件',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              StockStatusBadge(status: product.availabilityStatus),
            ],
          ),
        ],
      ),
    );
  }
}

/// 保固、運送、退貨。這些政策上移到獨立區塊，商品資訊區就不再重複一次。
class _ServiceBlock extends StatelessWidget {
  final Product product;

  const _ServiceBlock({required this.product});

  @override
  Widget build(BuildContext context) {
    return _DetailSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ServiceRow(
            icon: Icons.verified_user_outlined,
            label: '保固',
            value: product.warrantyInformation,
          ),
          const SizedBox(height: 10),
          _ServiceRow(
            icon: Icons.local_shipping_outlined,
            label: '運送',
            value: product.shippingInformation,
          ),
          const SizedBox(height: 10),
          _ServiceRow(
            icon: Icons.assignment_return_outlined,
            label: '退貨',
            value: product.returnPolicy,
          ),
        ],
      ),
    );
  }
}

/// 一列服務保障：圖示 + 標籤 + 內容。
class _ServiceRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ServiceRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        SizedBox(
          width: 48,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

/// 商品描述。
class _DescriptionBlock extends StatelessWidget {
  final Product product;

  const _DescriptionBlock({required this.product});

  @override
  Widget build(BuildContext context) {
    return _DetailSection(
      title: '商品描述',
      child: Text(
        product.description,
        style: const TextStyle(
          fontSize: 14,
          height: 1.5,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

/// 尺寸、重量、分類。
class _SpecBlock extends StatelessWidget {
  final Product product;

  const _SpecBlock({required this.product});

  @override
  Widget build(BuildContext context) {
    final d = product.dimensions;

    return _DetailSection(
      title: '商品資訊',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProductSpecRow(
            label: '尺寸',
            value: '寬 ${_number(d.width)} × 高 ${_number(d.height)} '
                '× 深 ${_number(d.depth)}',
          ),
          ProductSpecRow(label: '重量', value: '${product.weight} 公克'),
          ProductSpecRow(
            label: '分類',
            value: productCategoryLabel(product.category),
          ),
        ],
      ),
    );
  }

  String _number(double value) => value.toStringAsFixed(2);
}

/// 標籤以 chip 形式呈現。樣式全部來自 `chipTheme`。
class _TagBlock extends StatelessWidget {
  final List<String> tags;

  const _TagBlock({required this.tags});

  @override
  Widget build(BuildContext context) {
    return _DetailSection(
      title: '標籤',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tag in tags)
            Chip(
              label: Text(tag),
              // ChipThemeData 沒有這個屬性，只能留在這裡。
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
        ],
      ),
    );
  }
}

/// 評論列表。筆數少，直接排在同一個捲動區內。
class _ReviewBlock extends StatelessWidget {
  final Product product;

  const _ReviewBlock({required this.product});

  @override
  Widget build(BuildContext context) {
    final reviews = product.reviews;

    if (reviews.isEmpty) {
      return const _DetailSection(
        title: '評論',
        child: Text(
          '目前沒有評論',
          style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),
      );
    }

    return _DetailSection(
      title: '評論',
      trailing: Text(
        '共 ${reviews.length} 則',
        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final review in reviews) ProductReviewTile(review: review),
        ],
      ),
    );
  }
}

/// 白底區塊容器，可帶標題與標題右側的補充資訊。
class _DetailSection extends StatelessWidget {
  final String? title;

  /// 標題列右側的內容（例如「共 N 則」）。
  final Widget? trailing;

  /// 與上一個區塊的間隙。需要與上方區塊貼合成一個色塊時傳 0。
  final double topSpacing;

  final Widget child;

  const _DetailSection({
    required this.child,
    this.title,
    this.trailing,
    this.topSpacing = 8,
  });

  @override
  Widget build(BuildContext context) {
    final sectionTitle = title;
    final sectionTrailing = trailing;

    return Container(
      margin: EdgeInsets.only(top: topSpacing),
      padding: const EdgeInsets.all(16),
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sectionTitle != null) ...[
            Row(
              children: [
                Text(
                  sectionTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (sectionTrailing != null) ...[
                  const Spacer(),
                  sectionTrailing,
                ],
              ],
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}
