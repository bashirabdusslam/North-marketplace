import 'package:flutter/material.dart';

class AppColors {
  static const orange = Color(0xFFF68B1E); // brand accent
  static const ink = Color(0xFF1C1C1E);
  static const muted = Color(0xFF8A8A8E);
  static const surface = Color(0xFFF7F7F8);
  static const success = Color(0xFF1FA463);
}

class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.orange, primary: AppColors.orange);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white, foregroundColor: AppColors.ink, elevation: 0, centerTitle: false),
      cardTheme: CardThemeData(
        elevation: 0, color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFEDEDED)))),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: AppColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
    );
  }
}
