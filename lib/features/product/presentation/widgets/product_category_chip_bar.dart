import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_category.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_category_label.dart';

/// 分類列的固定高度。永遠掛載（三種狀態都是這個高度），載入完成時版面不跳動。
const double _barHeight = 44;

/// 單顆 chip 的高度，加上上下各 6 的外距剛好等於 [_barHeight]。
const double _chipHeight = 32;

/// AppBar 底部的橫向分類列。
///
/// 掛在 `AppBar.bottom` 而不是做成 `SliverPersistentHeader` ——
/// 它因此留在 `Scaffold` 層、完全不進入 body 的捲動區，
/// 列表頁的 `ScrollController`、載入更多的觸發位移、`RefreshIndicator`
/// 全都不必改。
///
/// 選中態一律以外部傳入的 [selectedSlug] 為準（來源是查詢條件），
/// **不用自己的 setState 記選中值** —— 那會產生兩份真相，
/// 關鍵字搜尋自動清掉分類時 chip 不會跟著熄滅。
class ProductCategoryChipBar extends StatelessWidget
    implements PreferredSizeWidget {
  final AsyncValue<List<ProductCategory>> categoriesAsync;

  /// 目前選中的分類 slug；`null` 代表「全部」。
  final String? selectedSlug;

  /// 點選分類；「全部」會傳 `null`。
  final ValueChanged<String?> onSelected;

  /// 分類載入失敗時的重試。
  final VoidCallback onRetry;

  const ProductCategoryChipBar({
    required this.categoriesAsync,
    required this.selectedSlug,
    required this.onSelected,
    required this.onRetry,
    super.key,
  });

  @override
  Size get preferredSize => const Size.fromHeight(_barHeight);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _barHeight,
      color: AppColors.appBackground,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        children: [
          // 「全部」永遠在最前面，三種狀態都有，使用者隨時回得去。
          _CategoryChip(
            label: kAllCategoryLabel,
            selected: selectedSlug == null,
            onTap: () => onSelected(null),
          ),
          ...categoriesAsync.when(
            loading: () => const [
              _SkeletonChip(),
              _SkeletonChip(),
              _SkeletonChip(),
              _SkeletonChip(),
            ],
            error: (error, _) => [_ErrorTail(onRetry: onRetry)],
            data: (categories) => [
              for (final category in categories)
                _CategoryChip(
                  label: productCategoryLabel(
                    category.slug,
                    fallbackName: category.name,
                  ),
                  selected: selectedSlug == category.slug,
                  onTap: () => onSelected(category.slug),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 單顆分類 chip。
///
/// 不用 `ChoiceChip` —— 它的內距與 tap target 壓不到 32 高，
/// 硬壓要覆寫五六個屬性，自己組 `Material` + `InkWell` 反而更短。
class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Material(
        color: selected ? AppColors.primarySoft : AppColors.surface,
        borderRadius: BorderRadius.circular(2),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(2),
          child: Container(
            height: _chipHeight,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
              ),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                color:
                    selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 載入中的灰色佔位 chip。
class _SkeletonChip extends StatelessWidget {
  const _SkeletonChip();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Container(
        width: 64,
        height: _chipHeight,
        decoration: BoxDecoration(
          color: AppColors.grey200,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// 分類載入失敗時接在「全部」後面的訊息與重試鈕。
class _ErrorTail extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorTail({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '分類載入失敗',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          InkWell(
            onTap: onRetry,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(
                '重試',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
