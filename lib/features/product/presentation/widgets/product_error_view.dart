import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 從 provider 拋出的例外取出可顯示給使用者的中文訊息。
///
/// provider 以 `Exception(繁體中文訊息)` 表達失敗，`toString()` 會多一段
/// `Exception: ` 前綴 —— 必須去掉，否則畫面會出現例外類別名。
/// 遇到非預期的例外型別時一律改用兜底訊息，不把技術細節顯示出去。
String productErrorMessage(Object error) {
  const prefix = 'Exception: ';
  final text = error.toString();

  if (text.startsWith(prefix) && text.length > prefix.length) {
    return text.substring(prefix.length);
  }
  return '發生錯誤，請稍後再試';
}

/// 載入失敗時的整頁畫面：中文訊息 + 重試按鈕。
class ProductErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  const ProductErrorView({
    required this.error,
    required this.onRetry,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off,
              size: 48,
              color: AppColors.textDisabled,
            ),
            const SizedBox(height: 16),
            Text(
              productErrorMessage(error),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('重試'),
            ),
          ],
        ),
      ),
    );
  }
}
