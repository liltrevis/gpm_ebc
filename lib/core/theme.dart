import 'package:flutter/material.dart';

/// Theme de l'application (couleurs militaires sobres).
class AppTheme {
  static const Color olive = Color(0xFF4B5320);
  static const Color green = Color(0xFF2E7D32);
  static const Color amber = Color(0xFFF9A825);
  static const Color red = Color(0xFFC62828);
  static const Color slate = Color(0xFF37474F);

  static ThemeData _base(Brightness luminosite) {
    final sombre = luminosite == Brightness.dark;
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: slate,
        primary: slate,
        brightness: luminosite,
      ),
      scaffoldBackgroundColor:
          sombre ? const Color(0xFF12151A) : const Color(0xFFF4F5F7),
      appBarTheme: AppBarTheme(
        backgroundColor: sombre ? const Color(0xFF1B2026) : slate,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
      cardTheme: CardThemeData(
        color: sombre ? const Color(0xFF1B2026) : null,
        elevation: sombre ? 1.0 : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: sombre ? const Color(0xFF2A3138) : const Color(0xFFE0E3E8),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: sombre ? const Color(0xFF2A3138) : const Color(0xFFE0E3E8),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: sombre ? const Color(0xFFB0BEC5) : null,
        textColor: sombre ? const Color(0xFFE8EAED) : null,
      ),
    );
    return base;
  }

  static ThemeData light() => _base(Brightness.light);

  static ThemeData dark() => _base(Brightness.dark);
}
