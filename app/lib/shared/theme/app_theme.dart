import 'package:flutter/material.dart';

class AppColors {
  static const orange = Color(0xFFF68B1E); // brand accent
  static const orangeDark = Color(0xFFD9700A);
  static const ink = Color(0xFF1C1C1E);
  static const muted = Color(0xFF8A8A8E);
  static const surface = Color(0xFFF5F5F7);
  static const line = Color(0xFFEDEDED);
  static const success = Color(0xFF1FA463);
  static const danger = Color(0xFFE5484D);
  static const info = Color(0xFF3E7BFA);
}

class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.orange, primary: AppColors.orange, surface: Colors.white);
    final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFFAFAFB),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white, foregroundColor: AppColors.ink, elevation: 0, scrolledUnderElevation: .5,
        surfaceTintColor: Colors.transparent, centerTitle: false,
        titleTextStyle: TextStyle(color: AppColors.ink, fontSize: 19, fontWeight: FontWeight.w800)),
      cardTheme: CardThemeData(
        elevation: 0, color: Colors.white, margin: EdgeInsets.zero, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppColors.line))),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 48), shape: round,
            textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48), shape: round,
            side: const BorderSide(color: AppColors.line))),
      chipTheme: ChipThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          side: const BorderSide(color: AppColors.line)),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, height: 66,
        indicatorColor: AppColors.orange.withValues(alpha: .15),
        labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: AppColors.surface, isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.orange, width: 1.5))),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dividerTheme: const DividerThemeData(color: AppColors.line, space: 1),
    );
  }
}
