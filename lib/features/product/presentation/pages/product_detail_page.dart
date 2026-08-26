import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/providers/product_detail_provider.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_error_view.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_image.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_price.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_rating.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_review_tile.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_spec_row.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/stock_status_badge.dart';

/// 商品詳情頁。資料一律重新向 API 取得，不沿用列表帶來的資料。
class ProductDetailPage extends ConsumerWidget {
  final int productId;

  const ProductDetailPage({required this.productId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productAsync = ref.watch(productDetailProvider(productId));

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(title: const Text('商品詳情')),
      body: productAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ProductErrorView(
          error: error,
          onRetry: () => ref.invalidate(productDetailProvider(productId)),
        ),
        data: (product) => _DetailBody(product: product),
      ),
    );
  }
}

/// 詳情內容。整頁一起捲動，因此各區塊都放在同一個 `Column` 裡。
class _DetailBody extends StatelessWidget {
  final Product product;

  const _DetailBody({required this.product});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: ProductImage(
              url: product.images.isNotEmpty
                  ? product.images.first
                  : product.thumbnail,
              fit: BoxFit.contain,
            ),
          ),
          _Section(child: _Summary(product: product)),
          _Section(
            title: '商品描述',
            child: Text(
              product.description,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          _Section(title: '商品資訊', child: _Specs(product: product)),
          if (product.tags.isNotEmpty)
            _Section(title: '標籤', child: _Tags(tags: product.tags)),
          _Section(title: '評論', child: _Reviews(product: product)),
        ],
      ),
    );
  }
}

/// 白底區塊容器，可帶標題。
class _Section extends StatelessWidget {
  final String? title;
  final Widget child;

  const _Section({required this.child, this.title});

  @override
  Widget build(BuildContext context) {
    final sectionTitle = title;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sectionTitle != null) ...[
            Text(
              sectionTitle,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

/// 標題、品牌、分類、價格、評分與庫存狀態。
class _Summary extends StatelessWidget {
  final Product product;

  const _Summary({required this.product});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product.title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          // 部分商品沒有品牌，以「未提供」代替，不顯示 null。
          '品牌：${product.brand ?? '未提供'}　分類：${product.category}',
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        ProductPrice(product: product, fontSize: 22),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ProductRating(rating: product.rating, fontSize: 14),
            Text(
              '庫存 ${product.stock} 件',
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            StockStatusBadge(status: product.availabilityStatus),
          ],
        ),
      ],
    );
  }
}

/// 尺寸與各項政策。
class _Specs extends StatelessWidget {
  final Product product;

  const _Specs({required this.product});

  @override
  Widget build(BuildContext context) {
    final d = product.dimensions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProductSpecRow(
          label: '尺寸',
          value: '寬 ${_number(d.width)} × 高 ${_number(d.height)} '
              '× 深 ${_number(d.depth)}',
        ),
        ProductSpecRow(label: '保固', value: product.warrantyInformation),
        ProductSpecRow(label: '運送', value: product.shippingInformation),
        ProductSpecRow(label: '退貨政策', value: product.returnPolicy),
      ],
    );
  }

  String _number(double value) => value.toStringAsFixed(2);
}

/// 標籤以 chip 形式呈現。
class _Tags extends StatelessWidget {
  final List<String> tags;

  const _Tags({required this.tags});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final tag in tags)
          Chip(
            label: Text(tag),
            backgroundColor: AppColors.grey200,
            side: const BorderSide(color: AppColors.border),
            labelStyle: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
      ],
    );
  }
}

/// 評論列表。筆數少，直接排在同一個捲動區內。
class _Reviews extends StatelessWidget {
  final Product product;

  const _Reviews({required this.product});

  @override
  Widget build(BuildContext context) {
    if (product.reviews.isEmpty) {
      return const Text(
        '目前沒有評論',
        style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, review) in product.reviews.indexed) ...[
          if (index > 0) const SizedBox(height: 8),
          ProductReviewTile(review: review),
        ],
      ],
    );
  }
}
