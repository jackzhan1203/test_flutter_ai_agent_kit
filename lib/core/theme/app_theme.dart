import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 全域主題。色值一律取自 [AppColors]，此處不出現任何字面色值。
abstract final class AppTheme {
  /// 電商風格的統一圓角。M3 預設的 20 太圓，會失去購物 App 的方正感。
  static const double _radius = 4;

  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.appBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          error: AppColors.error,
          surface: AppColors.surface,
          // 以下四個原本靠 seed 碰巧推出正確的值，顯式指定把運氣變成契約。
          onPrimary: AppColors.white,
          onError: AppColors.white,
          onSurface: AppColors.textPrimary,
          outline: AppColors.border,
          // M3 會用 surfaceTint 為有 elevation 的表面染色；
          // 品牌色改成橘之後白卡會泛淡橘，設成表面色等於關掉色染。
          surfaceTint: AppColors.surface,
        ),
        appBarTheme: const AppBarThemeData(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.white,
          elevation: 0,
          // 不設 0 的話 M3 會在捲動時疊一層 surfaceTint 把橘底弄髒，
          // 詳情頁沉浸式 AppBar 的透明度計算也會被污染。
          scrolledUnderElevation: 0,
          // 搜尋框當 title 時，centerTitle: true 會把它包進 Center、
          // 寬度縮成內容寬而非吃滿剩餘空間。
          centerTitle: false,
          titleTextStyle: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.white,
          ),
          iconTheme: IconThemeData(color: AppColors.white),
          actionsIconTheme: IconThemeData(color: AppColors.white),
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        cardTheme: const CardThemeData(
          color: AppColors.surface,
          elevation: 1,
          margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        // 這是全域樣式，只微調圓角與邊框色。
        // 搜尋框的膠囊造型由 ProductSearchBar 自己用完整的 InputDecoration 指定，
        // 不在這裡預先決定「未來所有輸入框都長得像搜尋框」。
        inputDecorationTheme: InputDecorationThemeData(
          filled: true,
          fillColor: AppColors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_radius),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_radius),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_radius),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
            disabledBackgroundColor: AppColors.grey300,
            disabledForegroundColor: AppColors.textDisabled,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_radius),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_radius),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_radius),
            ),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: AppColors.grey200,
          side: const BorderSide(color: AppColors.border),
          labelStyle: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_radius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        ),
        dividerTheme: const DividerThemeData(
          color: AppColors.divider,
          thickness: 1,
          space: 1,
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: AppColors.primary,
        ),
        // 底部操作列的四顆按鈕全靠 SnackBar 回饋，
        // M3 預設的 inverseSurface 深紫灰不受控，必須指定。
        snackBarTheme: SnackBarThemeData(
          backgroundColor: AppColors.textPrimary,
          contentTextStyle: const TextStyle(
            fontSize: 14,
            color: AppColors.white,
          ),
          actionTextColor: AppColors.primaryLight,
          behavior: SnackBarBehavior.floating,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_radius),
          ),
        ),
      );

  /// 鎖定系統字體縮放，避免使用者的字級設定撐破版面。
  ///
  /// 用法：`MaterialApp(builder: AppTheme.lockTextScale, ...)`
  ///
  /// **不要拿掉** —— 商品 Grid 卡的文字區是固定高度（見 `product_grid_card.dart`），
  /// 前提就是系統字級不會放大文字。
  static Widget lockTextScale(BuildContext context, Widget? child) {
    return MediaQuery.withNoTextScaling(
      child: child ?? const SizedBox.shrink(),
    );
  }
}
