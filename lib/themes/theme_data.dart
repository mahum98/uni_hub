import 'package:flutter/material.dart';

final ThemeData darkMode = ThemeData(
  colorScheme: ColorScheme.dark().copyWith(
    primary: Color(0xFF6D5499),
    secondary: Colors.grey.shade700,
    tertiary: Colors.grey.shade300,
    surface: Color(0xFF4A474E),
    onPrimary: Colors.white,
    onSurface: Colors.grey.shade50,
    errorContainer: Color(0xffBD6B78),
    error: Colors.red,
  ),
  cardColor: Color(0xffBD6B78),
  scaffoldBackgroundColor: Colors.grey.shade800,
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.grey.shade700,
    elevation: 1,
    iconTheme: IconThemeData(color: Colors.grey.shade200),
    titleTextStyle: TextStyle(
      color: Colors.grey.shade100,
      fontWeight: FontWeight.w600,
      fontSize: 18,
    ),
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: Colors.grey.shade900,
    selectedItemColor: Colors.deepPurple.shade300,
    unselectedItemColor: Colors.grey.shade500,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: Colors.deepPurple.shade400,
    foregroundColor: Colors.white,
  ),
  textTheme: TextTheme(
    headlineLarge: TextStyle(color: Colors.grey.shade200),
    headlineMedium: TextStyle(color: Colors.grey.shade300),
    headlineSmall: TextStyle(color: Colors.grey.shade400),
    bodyLarge: TextStyle(color: Colors.grey.shade200, fontSize: 16),
    // General text
    bodyMedium: TextStyle(color: Colors.grey.shade200, fontSize: 14),
    // Secondary text
    titleLarge: TextStyle(color: Colors.grey.shade500, fontSize: 14),
    // Labels or captions
    titleMedium:
        TextStyle(color: Colors.grey.shade400, fontSize: 12), // Muted labels
  ),
);

final ThemeData lightMode = ThemeData(
  colorScheme: ColorScheme.light().copyWith(
    primary: Colors.deepPurple.shade400,
    secondary: Colors.deepPurple.shade200,
    tertiary: Colors.deepOrange.shade50,
    surface: Colors.deepPurple.shade50,
    onPrimary: Colors.white,
    onSurface: Color(0xFF3A3A3C),
    errorContainer: Color(0xffED9AA8),
    error: Colors.red,
  ),
  cardColor: Color(0xffED9AA8),
  scaffoldBackgroundColor: Colors.white,
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.deepPurple.shade200,
    elevation: 1,
    iconTheme: IconThemeData(
      color: Colors.deepPurple.shade400,
    ),
    titleTextStyle: TextStyle(
      color: Color(0xFF3A3A3C),
      fontWeight: FontWeight.w600,
      fontSize: 18,
    ),
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: Colors.white,
    selectedItemColor: Colors.deepPurple.shade300,
    unselectedItemColor: Colors.grey.shade500,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: Colors.deepPurple.shade400,
    foregroundColor: Colors.white,
  ),
  textTheme: TextTheme(
    headlineLarge: TextStyle(color: Color(0xFF3A3A3C)),
    headlineMedium: TextStyle(color: Colors.grey.shade800),
    headlineSmall: TextStyle(color: Colors.grey.shade700),
    bodyLarge: TextStyle(
        color: Colors.grey.shade800, fontSize: 16, fontWeight: FontWeight.bold),
    // General text
    bodyMedium: TextStyle(color: Colors.grey.shade800, fontSize: 14),
    // Secondary text
    titleLarge: TextStyle(color: Colors.grey.shade700, fontSize: 14),
    // Labels or captions
    titleMedium:
        TextStyle(color: Colors.grey.shade500, fontSize: 12), // Muted labels
  ),
);
