import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_image.dart';

/// 商品圖輪播。
///
/// 抽成獨立的 `StatefulWidget`（`PageController` + 目前頁碼），
/// 詳情頁才能維持 `ConsumerWidget`。
class ProductImageCarousel extends StatefulWidget {
  final List<String> images;

  const ProductImageCarousel({required this.images, super.key});

  @override
  State<ProductImageCarousel> createState() => _ProductImageCarouselState();
}

class _ProductImageCarouselState extends State<ProductImageCarousel> {
  final PageController _pageController = PageController();

  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;

    // 呼叫端已會用 thumbnail 兜底，這裡再擋一層，確保永遠不會 RangeError。
    if (images.isEmpty) {
      return const ColoredBox(color: AppColors.grey100);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pageController,
          itemCount: images.length,
          onPageChanged: (index) => setState(() => _currentIndex = index),
          itemBuilder: (context, index) => ProductImage(url: images[index]),
        ),
        // 頂部漸層遮罩。同時保護沉浸式的白色返回鈕與**白色狀態列文字**——
        // 沒有它，白底商品圖上的時間與電量會完全看不見。
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: SizedBox(
              height: 96,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.overlayScrim,
                      // 同一個黑淡到全透明，不做色相位移。
                      AppColors.overlayScrim.withValues(alpha: 0),
                    ],
                  ),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        // 只有一張圖時不需要指示器。
        if (images.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 12,
            child: Center(
              child: _PageIndicator(
                count: images.length,
                currentIndex: _currentIndex,
              ),
            ),
          ),
      ],
    );
  }
}

/// 圓點指示器。放在半透明膠囊內，確保在白底商品圖上也看得見。
class _PageIndicator extends StatelessWidget {
  final int count;
  final int currentIndex;

  const _PageIndicator({required this.count, required this.currentIndex});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.overlayScrim,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == currentIndex
                    ? AppColors.white
                    : AppColors.white.withValues(alpha: 0.5),
              ),
            ),
        ],
      ),
    );
  }
}
