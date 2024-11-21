import 'package:flutter/material.dart';

final ThemeData darkMode = ThemeData(
  colorScheme: ColorScheme.dark().copyWith(
    primary: Colors.grey.shade900,
    secondary: Colors.grey.shade700,
    background: Colors.grey.shade900,
    surface: Colors.grey.shade800,
    onPrimary: Colors.white,
    onSurface: Colors.grey.shade50,
  ),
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
    bodyLarge:
        TextStyle(color: Colors.grey.shade200, fontSize: 16), // General text
    bodyMedium:
        TextStyle(color: Colors.grey.shade200, fontSize: 14), // Secondary text
    titleLarge: TextStyle(
        color: Colors.grey.shade300, fontSize: 12), // Labels or captions
    titleMedium:
        TextStyle(color: Colors.grey.shade400, fontSize: 10), // Muted labels
  ),
);

final ThemeData lightMode = ThemeData(
  colorScheme: ColorScheme.light().copyWith(
    primary: Colors.deepPurple.shade300,
    secondary: Colors.deepPurple.shade100,
    background: Color(0xFFF8F8F9),
    surface: Colors.deepPurple.shade50,
    onPrimary: Colors.white,
    onSurface: Color(0xFF3A3A3C),
  ),
  scaffoldBackgroundColor: Color(0xFFF8F8F9),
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
    headlineSmall: TextStyle(color: Colors.grey.shade500),
    bodyLarge:
        TextStyle(color: Colors.grey.shade800, fontSize: 16), // General text
    bodyMedium:
        TextStyle(color: Colors.grey.shade800, fontSize: 14), // Secondary text
    titleLarge: TextStyle(
        color: Colors.grey.shade500, fontSize: 12), // Labels or captions
    titleMedium:
        TextStyle(color: Colors.grey.shade400, fontSize: 10), // Muted labels
  ),
);
