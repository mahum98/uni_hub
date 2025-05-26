import 'package:flutter/material.dart';

class AppColors {
  static const Color primary =
      Colors.deepPurple; // Purple accent (vibrant, Instagram-like)
  static const Color secondary =
      Colors.deepPurpleAccent; // Purple accent (vibrant, Instagram-like)

  static const Color background =
      Color(0xFFFFFFFF); // Pure white for light mode
  static const Color surface = Color(0xFFF5F5F5);
  static const Color onPrimary = Colors.white;
  static const Color onSurface = Color(0xFF1C1C1E); // Near-black for text/icons
  static const Color muted = Color(0xFF8E8E93); // Gray for secondary text/icons
  static const Color divider = Color(0xFFE5E5EA); // Subtle gray for dividers
  static const Color backgroundDark = Color(0xFF1C1C1E); // Dark mode background
  static const Color surfaceDark = Color(0xFF2C2C2E); // Dark mode surface
  static const Color onSurfaceDark =
      Color(0xFFFFFFFF); // White for dark mode text/icons
  static const Color mutedDark =
      Color(0xFF8E8E93); // Same muted gray for dark mode
}

const TextTheme minimalTextTheme = TextTheme(
  headlineLarge: TextStyle(
      fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.onSurface),
  headlineMedium: TextStyle(
      fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.onSurface),
  bodyLarge: TextStyle(
      fontSize: 16, fontWeight: FontWeight.normal, color: AppColors.onSurface),
  bodyMedium: TextStyle(
      fontSize: 14, fontWeight: FontWeight.normal, color: AppColors.onSurface),
  labelLarge: TextStyle(
      fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary),
  // Buttons
  labelMedium: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.normal,
      color: AppColors.muted), // Secondary text
);

const TextTheme minimalTextThemeDark = TextTheme(
  headlineLarge: TextStyle(
      fontSize: 28,
      fontWeight: FontWeight.bold,
      color: AppColors.onSurfaceDark),
  headlineMedium: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: AppColors.onSurfaceDark),
  bodyLarge: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.normal,
      color: AppColors.onSurfaceDark),
  bodyMedium: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.normal,
      color: AppColors.onSurfaceDark),
  labelLarge: TextStyle(
      fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary),
  labelMedium: TextStyle(
      fontSize: 12, fontWeight: FontWeight.normal, color: AppColors.mutedDark),
);

final ThemeData lightMode = ThemeData(
  colorScheme: ColorScheme.light().copyWith(
    primary: AppColors.primary,
    surface: AppColors.surface,
    background: AppColors.background,
    onSurface: AppColors.onSurface,
    onPrimary: AppColors.background, // White text on primary buttons
  ),
  scaffoldBackgroundColor: AppColors.background,
  appBarTheme: AppBarTheme(
    backgroundColor: AppColors.primary,
    elevation: 0, // Flat, minimal look
    iconTheme: IconThemeData(color: AppColors.onPrimary),
    titleTextStyle: TextStyle(
      color: AppColors.onPrimary,
      fontSize: 20,
      fontWeight: FontWeight.w600,
    ),
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: AppColors.background,
    selectedItemColor: AppColors.primary,
    unselectedItemColor: AppColors.muted,
    elevation: 0,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: AppColors.primary,
    foregroundColor: AppColors.background,
  ),
  textTheme: minimalTextTheme,
  iconTheme: IconThemeData(color: AppColors.onSurface),
  dividerTheme: DividerThemeData(color: AppColors.divider, thickness: 1),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.background,
      textStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  ),
);

final ThemeData darkMode = ThemeData(
  colorScheme: ColorScheme.dark().copyWith(
    primary: AppColors.primary,
    surface: AppColors.surfaceDark,
    background: AppColors.backgroundDark,
    onSurface: AppColors.onSurfaceDark,
    onPrimary: AppColors.background,
  ),
  scaffoldBackgroundColor: AppColors.backgroundDark,
  appBarTheme: AppBarTheme(
    backgroundColor: AppColors.backgroundDark,
    elevation: 0,
    iconTheme: IconThemeData(color: AppColors.onSurfaceDark),
    titleTextStyle: TextStyle(
      color: AppColors.onSurfaceDark,
      fontSize: 20,
      fontWeight: FontWeight.w600,
    ),
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: AppColors.backgroundDark,
    selectedItemColor: AppColors.primary,
    unselectedItemColor: AppColors.mutedDark,
    elevation: 0,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: AppColors.primary,
    foregroundColor: AppColors.background,
  ),
  textTheme: minimalTextThemeDark,
  iconTheme: IconThemeData(color: AppColors.onSurfaceDark),
  dividerTheme: DividerThemeData(color: AppColors.divider, thickness: 1),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.background,
      textStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  ),
);
