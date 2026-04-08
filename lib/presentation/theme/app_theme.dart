import 'package:flutter/material.dart';

class AppColors {
  // Light theme colors
  static const Color lightPrimary = Color(0xFF0066FF);
  static const Color lightSecondary = Color(0xFF425977);
  static const Color lightTertiary = Color(0xFF3FD2F2);
  static const Color lightNeutral = Color(0xFFF8F9FB);

  // Dark theme colors
  static const Color darkPrimary = Color(0xFF0066FF);
  static const Color darkSecondary = Color(0xFFFF7A00);
  static const Color darkTertiary = Color(0xFF34C759);
  static const Color darkNeutral = Color(0xFF0F172A);

  static const ColorScheme lightColorScheme = ColorScheme.light(
    primary: lightPrimary,
    secondary: lightSecondary,
    tertiary: lightTertiary,
    surface: lightNeutral,
  );

  static const ColorScheme darkColorScheme = ColorScheme.dark(
    primary: darkPrimary,
    secondary: darkSecondary,
    tertiary: darkTertiary,
    surface: darkNeutral,
  );
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: AppColors.lightColorScheme,
      scaffoldBackgroundColor: AppColors.lightNeutral,
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: AppColors.darkColorScheme,
      scaffoldBackgroundColor: AppColors.darkNeutral,
    );
  }
}
