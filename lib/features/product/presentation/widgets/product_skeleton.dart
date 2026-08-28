import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_grid_card.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_list_tile.dart';

/// 骨架要顯示幾筆。約略填滿一般手機的一屏。
const int _skeletonItemCount = 6;

/// 首次載入中的兩欄骨架。
///
/// 版型與 [ProductGridCard] 共用同一組 [kProductGridSpacing] /
/// [kProductGridInfoHeight]，資料回來時版面不會跳動。
/// 刻意不做閃光動畫，也不引入任何 skeleton 套件。
class ProductGridSkeleton extends StatelessWidget {
  const ProductGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 兩欄：扣掉左右 padding 與中間一道間距，共三個 spacing。
        final itemWidth =
            (constraints.maxWidth - kProductGridSpacing * 3) / 2;

        return GridView.builder(
          // 骨架不需要捲動，也不該讓使用者以為可以往下看。
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(kProductGridSpacing),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: kProductGridSpacing,
            mainAxisSpacing: kProductGridSpacing,
            mainAxisExtent: itemWidth + kProductGridInfoHeight,
          ),
          itemCount: _skeletonItemCount,
          itemBuilder: (_, _) => const _SkeletonCard(),
        );
      },
    );
  }
}

/// 首次載入中的單欄骨架。
///
/// 版型對齊 [ProductListTile]（縮圖 100、內距 10、間隔 8），
/// 切換到單欄版面時 loading 畫面才不會長得像另一種版面。
class ProductListSkeleton extends StatelessWidget {
  const ProductListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(kProductGridSpacing),
      itemCount: _skeletonItemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, _) => const _SkeletonTile(),
    );
  }
}

/// 單張兩欄骨架卡：灰色的正方形圖片區與四條灰色文字條。
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(4),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AspectRatio(
            aspectRatio: 1,
            child: ColoredBox(color: AppColors.grey200),
          ),
          SizedBox(
            height: kProductGridInfoHeight,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  _SkeletonBar(widthFactor: 1, height: 12),
                  SizedBox(height: 6),
                  _SkeletonBar(widthFactor: 0.7, height: 12),
                  Spacer(),
                  _SkeletonBar(widthFactor: 0.5, height: 16),
                  SizedBox(height: 6),
                  _SkeletonBar(widthFactor: 0.35, height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 單張橫式骨架項目：左側 100×100 灰色縮圖 + 右側四條文字條。
class _SkeletonTile extends StatelessWidget {
  const _SkeletonTile();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(4),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 100,
              height: 100,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.grey200,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: SizedBox(
                height: 100,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SkeletonBar(widthFactor: 1, height: 14),
                    SizedBox(height: 6),
                    _SkeletonBar(widthFactor: 0.55, height: 14),
                    SizedBox(height: 10),
                    _SkeletonBar(widthFactor: 0.4, height: 18),
                    Spacer(),
                    _SkeletonBar(widthFactor: 0.6, height: 14),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 一條灰色佔位條。[widthFactor] 是佔可用寬度的比例。
class _SkeletonBar extends StatelessWidget {
  final double widthFactor;
  final double height;

  const _SkeletonBar({required this.widthFactor, required this.height});

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: AppColors.grey200,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
