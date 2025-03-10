import 'package:flutter/material.dart';

// Centralized color palette for maintainability
class AppColors {
  static const Color primary = Color(0xFF6D5499); // Consistent primary color
  static const Color secondaryDark = Color(0xFF616161); // grey.shade700
  static const Color secondaryLight = Color(0xFF9575CD); // deepPurple.shade200
  static const Color tertiaryDark = Color(0xFFB0BEC5); // grey.shade300
  static const Color tertiaryLight = Color(0xFFFFF3E0); // deepOrange.shade50
  static const Color surfaceDark = Color(0xFF4A474E);
  static const Color surfaceLight = Color(0xFFEDE7F6); // deepPurple.shade50
  static const Color errorContainerDark = Color(0xFFBD6B78);
  static const Color errorContainerLight = Color(0xFFED9AA8);
  static const Color scaffoldBackgroundDark = Color(0xFF212121); // grey.shade800
  static const Color scaffoldBackgroundLight = Colors.white;
  static const Color appBarDark = Color(0xFF616161); // grey.shade700
  static const Color appBarLight = Color(0xFF9575CD); // deepPurple.shade200
  static const Color bottomNavDark = Color(0xFF121212); // grey.shade900
  static const Color bottomNavLight = Colors.white;
  static const Color onSurfaceDark = Color(0xFFE0E0E0); // grey.shade200 (adjusted for contrast)
  static const Color onSurfaceLight = Color(0xFF3A3A3C);
  static const Color onPrimary = Colors.white;
  static const Color textDark = Color(0xFFE0E0E0); // grey.shade200 (adjusted)
  static const Color textLight = Color(0xFF424242); // grey.shade800
  static const Color mutedDark = Color(0xFFB0BEC5); // grey.shade300
  static const Color mutedLight = Color(0xFF757575); // grey.shade500
}

final ThemeData darkMode = ThemeData(
  colorScheme: ColorScheme.dark().copyWith(
    primary: AppColors.primary,
    secondary: AppColors.secondaryDark,
    tertiary: AppColors.tertiaryDark,
    surface: AppColors.surfaceDark,
    onPrimary: AppColors.onPrimary,
    onSurface: AppColors.onSurfaceDark, // Adjusted for contrast
    errorContainer: AppColors.errorContainerDark,
    error: Colors.red,
  ),
  cardColor: AppColors.errorContainerDark,
  scaffoldBackgroundColor: AppColors.scaffoldBackgroundDark,
  appBarTheme: AppBarTheme(
    backgroundColor: AppColors.appBarDark,
    elevation: 1,
    iconTheme: IconThemeData(color: AppColors.mutedDark),
    titleTextStyle: TextStyle(
      color: AppColors.onSurfaceDark,
      fontWeight: FontWeight.w600,
      fontSize: 18,
    ),
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: AppColors.bottomNavDark,
    selectedItemColor: AppColors.primary,
    unselectedItemColor: AppColors.mutedDark,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: AppColors.primary,
    foregroundColor: AppColors.onPrimary,
  ),
  textTheme: const TextTheme(
    headlineLarge: TextStyle(color: AppColors.textDark, fontSize: 32),
    headlineMedium: TextStyle(color: AppColors.mutedDark, fontSize: 24),
    headlineSmall: TextStyle(color: AppColors.mutedDark, fontSize: 18),
    bodyLarge: TextStyle(color: AppColors.textDark, fontSize: 16),
    bodyMedium: TextStyle(color: AppColors.textDark, fontSize: 14),
    bodySmall: TextStyle(color: AppColors.mutedDark, fontSize: 12),
    titleLarge: TextStyle(color: AppColors.mutedDark, fontSize: 14),
    titleMedium: TextStyle(color: AppColors.mutedDark, fontSize: 12),
    labelLarge: TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.w600),
  ),
  buttonTheme: const ButtonThemeData(
    buttonColor: AppColors.primary,
    textTheme: ButtonTextTheme.primary,
  ),
  iconTheme: IconThemeData(color: AppColors.onSurfaceDark),
  dividerTheme: const DividerThemeData(color: AppColors.mutedDark, thickness: 1),
);

final ThemeData lightMode = ThemeData(
  colorScheme: ColorScheme.light().copyWith(
    primary: AppColors.primary, // Consistent with dark mode
    secondary: AppColors.secondaryLight,
    tertiary: AppColors.tertiaryLight,
    surface: AppColors.surfaceLight,
    onPrimary: AppColors.onPrimary,
    onSurface: AppColors.onSurfaceLight,
    errorContainer: AppColors.errorContainerLight,
    error: Colors.red,
  ),
  cardColor: AppColors.errorContainerLight,
  scaffoldBackgroundColor: AppColors.scaffoldBackgroundLight,
  appBarTheme: AppBarTheme(
    backgroundColor: AppColors.appBarLight,
    elevation: 1,
    iconTheme: IconThemeData(color: AppColors.primary),
    titleTextStyle: TextStyle(
      color: AppColors.onSurfaceLight,
      fontWeight: FontWeight.w600,
      fontSize: 18,
    ),
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: AppColors.bottomNavLight,
    selectedItemColor: AppColors.primary,
    unselectedItemColor: AppColors.mutedLight,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: AppColors.primary,
    foregroundColor: AppColors.onPrimary,
  ),
  textTheme: const TextTheme(
    headlineLarge: TextStyle(color: AppColors.textLight, fontSize: 32),
    headlineMedium: TextStyle(color: AppColors.textLight, fontSize: 24),
    headlineSmall: TextStyle(color: AppColors.mutedLight, fontSize: 18),
    bodyLarge: TextStyle(color: AppColors.textLight, fontSize: 16),
    bodyMedium: TextStyle(color: AppColors.textLight, fontSize: 14),
    bodySmall: TextStyle(color: AppColors.mutedLight, fontSize: 12),
    titleLarge: TextStyle(color: AppColors.mutedLight, fontSize: 14),
    titleMedium: TextStyle(color: AppColors.mutedLight, fontSize: 12),
    labelLarge: TextStyle(color: AppColors.textLight, fontSize: 14, fontWeight: FontWeight.w600),
  ),
  buttonTheme: const ButtonThemeData(
    buttonColor: AppColors.primary,
    textTheme: ButtonTextTheme.primary,
  ),
  iconTheme: IconThemeData(color: AppColors.onSurfaceLight),
  dividerTheme: const DividerThemeData(color: AppColors.mutedLight, thickness: 1),
);