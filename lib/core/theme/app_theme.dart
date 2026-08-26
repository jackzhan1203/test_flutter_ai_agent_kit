import 'package:flutter/material.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_colors.dart';

/// 全域主題。色值一律取自 [AppColors]，此處不出現任何字面色值。
abstract final class AppTheme {
  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.appBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          error: AppColors.error,
          surface: AppColors.surface,
        ),
        appBarTheme: const AppBarThemeData(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.white,
          elevation: 0,
          centerTitle: true,
        ),
        cardTheme: const CardThemeData(
          color: AppColors.surface,
          elevation: 1,
          margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        inputDecorationTheme: const InputDecorationThemeData(
          filled: true,
          fillColor: AppColors.white,
          border: OutlineInputBorder(),
        ),
      );

  /// 鎖定系統字體縮放，避免使用者的字級設定撐破版面。
  ///
  /// 用法：`MaterialApp(builder: AppTheme.lockTextScale, ...)`
  static Widget lockTextScale(BuildContext context, Widget? child) {
    return MediaQuery.withNoTextScaling(
      child: child ?? const SizedBox.shrink(),
    );
  }
}
