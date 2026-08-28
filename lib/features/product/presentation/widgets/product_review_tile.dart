import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_review.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_rating.dart';

/// 單則評論。白底 + 底部分隔線，多則排在一起像評論串而不是一堆灰色方塊。
class ProductReviewTile extends StatelessWidget {
  final ProductReview review;

  const ProductReviewTile({required this.review, super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ReviewerAvatar(name: review.reviewerName),
              const SizedBox(width: 10),
              Expanded(child: _ReviewContent(review: review)),
            ],
          ),
        ),
        const Divider(),
      ],
    );
  }
}

/// 評論者頭像：淡橘底圓形 + 姓名首字。後端沒有頭像圖，不編造。
class _ReviewerAvatar extends StatelessWidget {
  final String name;

  const _ReviewerAvatar({required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primarySoft,
      ),
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

/// 頭像右側：姓名、日期、星等與內容。
class _ReviewContent extends StatelessWidget {
  final ProductReview review;

  const _ReviewContent({required this.review});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                review.reviewerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _formatDate(review.date),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ProductRating(
          rating: review.rating,
          fontSize: 11,
          showStars: true,
        ),
        const SizedBox(height: 6),
        Text(
          review.comment,
          style: const TextStyle(
            fontSize: 14,
            height: 1.4,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  /// 顯示格式 yyyy/MM/dd。後端給的是 UTC，先轉成當地時間再顯示。
  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}/$month/$day';
  }
}
