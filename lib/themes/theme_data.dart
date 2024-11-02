import 'package:flutter/material.dart';

ThemeData darkMode = ThemeData(
  colorScheme: ColorScheme.dark(
    primary: Colors.purple[600]!,
    secondary: Colors.purple[100]!,
    tertiary: Colors.purple[200]!,
    surface: Colors.grey[800]!,
    secondaryContainer: Colors.grey[700],
    background: Colors.black,
    onPrimary: Colors.white,
    onSecondary: Colors.white,
    onSurface: Colors.white,
  ),
  scaffoldBackgroundColor: Colors.black,
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.purple[600]!,
    elevation: 10,
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: Colors.black,
    selectedItemColor: Colors.purple[600]!,
    unselectedItemColor: Colors.grey,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: Colors.purple[600]!,
    foregroundColor: Colors.white,
  ),
  extensions: <ThemeExtension<dynamic>>[
    CustomColors(
      primaryContainerColor: Colors.orangeAccent[100]!,
      secondaryContainerColor: Colors.grey[700]!,
    ),
  ],
);

ThemeData lightMode = ThemeData(
  colorScheme: ColorScheme.light(
    primary: Colors.deepPurple[300]!,
    secondary: Colors.purple[100]!,
    tertiary: Colors.purple[200]!,
    surface: Colors.deepPurple[300]!,
    secondaryContainer: Colors.grey[200],
    background: Colors.white,
    onPrimary: Colors.white,
    onSecondary: Colors.black87,
    onSurface: Colors.black,
  ),
  scaffoldBackgroundColor: Colors.white,
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.purple[300]!,
    elevation: 5,
  ),
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: Colors.white,
    selectedItemColor: Colors.purple[300]!,
    unselectedItemColor: Colors.grey,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: Colors.purple[300]!,
    foregroundColor: Colors.white,
  ),
  extensions: <ThemeExtension<dynamic>>[
    CustomColors(
      primaryContainerColor: Colors.orange[100]!,
      secondaryContainerColor: Colors.purple[50]!,
    ),
  ],
);

class CustomColors extends ThemeExtension<CustomColors> {
  final Color primaryContainerColor;
  final Color secondaryContainerColor;

  CustomColors({required this.primaryContainerColor, required this.secondaryContainerColor});

  @override
  CustomColors copyWith({Color? primaryContainerColor, Color? secondaryContainerColor}) {
    return CustomColors(
      primaryContainerColor: primaryContainerColor ?? this.primaryContainerColor,
      secondaryContainerColor: secondaryContainerColor ?? this.secondaryContainerColor,
    );
  }

  @override
  CustomColors lerp(ThemeExtension<CustomColors>? other, double t) {
    if (other is! CustomColors) {
      return this;
    }
    return CustomColors(
      primaryContainerColor: Color.lerp(primaryContainerColor, other.primaryContainerColor, t)!,
      secondaryContainerColor: Color.lerp(secondaryContainerColor, other.secondaryContainerColor, t)!,
    );
  }
}
