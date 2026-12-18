import 'package:flutter/material.dart';

/// Material 3 light/dark themes and traffic-light status palette.
abstract final class AppTheme {
  static const Color _seedColor = Color(0xFF1D4ED8);

  /// Traffic-light semantic colors (Green / Yellow / Red).
  static const Color trafficGreen = Color(0xFF16A34A);
  static const Color trafficGreenContainer = Color(0xFFDCFCE7);
  static const Color trafficGreenDarkContainer = Color(0xFF14532D);

  static const Color trafficYellow = Color(0xFFD97706);
  static const Color trafficYellowContainer = Color(0xFFFEF3C7);
  static const Color trafficYellowDarkContainer = Color(0xFF78350F);

  static const Color trafficRed = Color(0xFFDC2626);
  static const Color trafficRedContainer = Color(0xFFFEE2E2);
  static const Color trafficRedDarkContainer = Color(0xFF7F1D1D);

  /// Light Material 3 theme.
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
    );
    return _buildTheme(colorScheme);
  }

  /// Dark Material 3 theme.
  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.dark,
    );
    return _buildTheme(colorScheme);
  }

  static ThemeData _buildTheme(ColorScheme colorScheme) {
    final isDark = colorScheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: isDark
          ? colorScheme.surface
          : const Color(0xFFF8FAFC),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isDark ? colorScheme.surfaceContainerLow : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.4)
            : colorScheme.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}
