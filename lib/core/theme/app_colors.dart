import 'package:flutter/material.dart';

/// 全專案唯一色彩來源。
///
/// 禁止在 Widget 內硬編碼 `Color(0xFF...)` 或使用 `Colors.xxx`。
/// 新增色彩一律加在此處，並使用語意化命名（描述用途，不描述顏色）。
abstract final class AppColors {
  // 品牌色
  static const Color primary = Color(0xFF1976D2);
  static const Color primaryDark = Color(0xFF115293);
  static const Color primaryLight = Color(0xFF63A4FF);

  // 語意色
  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFED6C02);
  static const Color error = Color(0xFFD32F2F);
  static const Color info = Color(0xFF0288D1);

  // 評分
  static const Color ratingStar = Color(0xFFF5A623);

  // 背景與表面
  static const Color appBackground = Color(0xFFF5F6F8);
  static const Color surface = Color(0xFFFFFFFF);

  // 文字
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);
  static const Color textDisabled = Color(0xFFBDBDBD);

  // 中性
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color grey100 = Color(0xFFF5F5F5);
  static const Color grey200 = Color(0xFFEEEEEE);
  static const Color grey300 = Color(0xFFE0E0E0);
  static const Color border = Color(0xFFDDDDDD);
}
