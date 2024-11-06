import 'package:flutter/material.dart';

final ThemeData darkMode = ThemeData(
  colorScheme: const ColorScheme.dark().copyWith(
    primary: Colors.deepPurple.shade200, // Light purple
    secondary: Colors.grey.shade700,
    tertiary: Colors.deepPurple.shade100,
    surface: Colors.grey.shade900, // Dark grey surface
    secondaryContainer: Colors.grey.shade700,
    background: Colors.grey.shade900, // Dark grey background
    onPrimary: Colors.white,
    onSecondary: Colors.white,
    onSurface: Colors.white,
  ),
  scaffoldBackgroundColor: Colors.grey.shade900, // Dark grey background
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.deepPurple.shade200, // Light purple app bar
    elevation: 10,
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: Colors.grey.shade700,
    selectedItemColor: Colors.deepPurple.shade200,
    unselectedItemColor: Colors.grey.shade500,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: Colors.deepPurple.shade200,
    foregroundColor: Colors.white,
  ),
);

final ThemeData lightMode = ThemeData(
  colorScheme: const ColorScheme.light().copyWith(
    primary: Colors.deepPurple.shade300, // Deep purple for light mode
    secondary: Colors.deepPurple.shade50, // Light purple for secondary elements
    tertiary: Colors.deepPurple.shade200,
    surface: Colors.deepPurple.shade100, // Light purple surface
    secondaryContainer: Colors.grey.shade200,
    background: Colors.white, // White background
    onPrimary: Colors.white,
    onSecondary: Colors.black87,
    onSurface: Colors.black,
  ),
  scaffoldBackgroundColor: Colors.white, // White background for light mode
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.deepPurple.shade300, // Deep purple app bar
    elevation: 5,
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: Colors.white, // Light purple background
    selectedItemColor: Colors.deepPurple.shade300,
    unselectedItemColor: Colors.grey.shade500,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: Colors.deepPurple.shade300,
    foregroundColor: Colors.white,
  ),
);
