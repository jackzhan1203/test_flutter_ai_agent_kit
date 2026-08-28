import 'package:flutter/material.dart';

/// 全專案唯一色彩來源。
///
/// 禁止在 Widget 內硬編碼 `Color(0xFF...)` 或使用 `Colors.xxx`。
/// 新增色彩一律加在此處，並使用語意化命名（描述用途，不描述顏色）。
abstract final class AppColors {
  // 品牌色
  static const Color primary = Color(0xFFEE4D2D);
  static const Color primaryDark = Color(0xFFD2401E);
  static const Color primaryLight = Color(0xFFFF7337);

  /// 品牌色的極淡底色：選中的分類 chip、加入購物車鈕、評論頭像。
  static const Color primarySoft = Color(0xFFFFF0EC);

  // AppBar 與促銷區的漸層
  static const Color appBarGradientStart = Color(0xFFFF6633);
  static const Color appBarGradientEnd = Color(0xFFEE4D2D);

  // 語意色
  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFED6C02);
  static const Color error = Color(0xFFD32F2F);
  static const Color info = Color(0xFF0288D1);

  /// 促銷紅：促銷標籤實心底、庫存不足。
  ///
  /// 不用 [warning] —— 它與新的 [primary] 幾乎同色，實心底會被誤讀成品牌元素。
  static const Color promotion = Color(0xFFD0011B);

  // 折扣角標（黃底橘字，與品牌色語意分離，日後改配色不必動品牌色）
  static const Color discountBadgeBackground = Color(0xFFFFD839);
  static const Color discountBadgeText = Color(0xFFEE4D2D);

  // 價格
  /// 白底上的售價。
  static const Color priceHighlight = Color(0xFFEE4D2D);

  /// 橘底促銷區內的售價。
  static const Color priceOnPromotion = Color(0xFFFFFFFF);

  // 評分
  static const Color ratingStar = Color(0xFFF5A623);

  // 背景與表面
  static const Color appBackground = Color(0xFFF5F6F8);
  static const Color surface = Color(0xFFFFFFFF);

  /// 沉浸式圖片上的半透明黑，保護白色圖示與狀態列文字的可讀性。
  static const Color overlayScrim = Color(0x66000000);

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
  static const Color divider = Color(0xFFEEEEEE);
}
