import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 商品圖片。載入中顯示進度、載入失敗顯示替代圖示，不讓錯誤炸到畫面上。
///
/// 尺寸由外層決定（`SizedBox` 或 `AspectRatio`），本元件只負責填滿。
class ProductImage extends StatelessWidget {
  final String url;
  final BoxFit fit;

  const ProductImage({
    required this.url,
    this.fit = BoxFit.cover,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.grey100,
      child: Image.network(
        url,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: AppColors.textDisabled,
          ),
        ),
      ),
    );
  }
}
