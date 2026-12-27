import 'package:flutter/material.dart';

/// 类微信配色。
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF07C160);
  static const Color primaryPressed = Color(0xFF06AD56);
  static const Color background = Color(0xFFEDEDED);
  static const Color surface = Colors.white;
  static const Color appBar = Color(0xFFF7F7F7);
  static const Color bubbleMine = Color(0xFF95EC69);
  static const Color bubbleOther = Colors.white;
  static const Color divider = Color(0xFFE5E5E5);
  static const Color textPrimary = Color(0xFF1A1A1A);
  static const Color textSecondary = Color(0xFF8A8A8A);
  static const Color textTertiary = Color(0xFFB2B2B2);
  static const Color danger = Color(0xFFFA5151);
  static const Color unreadBadge = Color(0xFFFA5151);
}

/// 可切换的聊天背景（图片壁纸，铺满整个 App）。
enum AppBackgroundPreset {
  heart('粉色心动', 'assets/backgrounds/bg_heart.jpg'),
  mint('薄荷气泡', 'assets/backgrounds/bg_mint.jpg'),
  dawn('暖阳云朵', 'assets/backgrounds/bg_dawn.jpg');

  const AppBackgroundPreset(this.label, this.asset);

  final String label;
  final String asset;
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => lightFor(AppBackgroundPreset.heart);

  /// 按所选背景主题生成主题（其余样式保持一致）。
  static ThemeData lightFor(AppBackgroundPreset preset) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      surface: AppColors.surface,
      error: AppColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      // 页面本身透明，由 AppBackground 铺壁纸。
      scaffoldBackgroundColor: Colors.transparent,
      fontFamily: null,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white.withValues(alpha: 0.86),
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerColor: AppColors.divider,
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 0.6,
        space: 0.6,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: const TextStyle(color: AppColors.textTertiary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFB8E6CC),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primary),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF333333),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.textSecondary,
        textColor: AppColors.textPrimary,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          Colors.black.withValues(alpha: 0.18),
        ),
        radius: const Radius.circular(4),
      ),
    );
  }
}
