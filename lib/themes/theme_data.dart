import 'package:flutter/material.dart';

final ThemeData darkMode = ThemeData(
  colorScheme: const ColorScheme.dark().copyWith(
    primary: Colors.deepPurple.shade500, // Slightly lighter purple for contrast
    secondary: Colors.deepPurple.shade600, // Darker but consistent secondary
    tertiary: Colors.deepPurple.shade400,
    surface: Colors.grey.shade900, // Darker surface
    secondaryContainer: Colors.grey.shade800,
    background: Colors.black, // Black background for dark mode
    onPrimary: Colors.white,
    onSecondary: Colors.white70,
    onSurface: Colors.white, // Higher contrast white for clarity
  ),
  scaffoldBackgroundColor: Colors.black, // Black background for dark mode
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.deepPurple.shade600, // Aligns better with primary
    elevation: 5,
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: Colors.grey.shade900, // Darker background
    selectedItemColor: Colors.deepPurple.shade400, // Visible contrast
    unselectedItemColor: Colors.grey.shade600, // Slightly higher contrast
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: Colors.deepPurple.shade500, // Matches primary color
    foregroundColor: Colors.white,
  ),
);

final ThemeData lightMode = ThemeData(
  colorScheme: const ColorScheme.light().copyWith(
    primary: Colors.deepPurple.shade400, // Adjusted for better consistency
    secondary: Colors.deepPurple.shade100, // Light purple, more contrast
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
    backgroundColor: Colors.deepPurple.shade400, // Matches primary
    elevation: 5,
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: Colors.white, // Light background
    selectedItemColor: Colors.deepPurple.shade400,
    unselectedItemColor: Colors.grey.shade600, // Adjusted for consistency
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: Colors.deepPurple.shade400, // Matches primary
    foregroundColor: Colors.white,
  ),
);
