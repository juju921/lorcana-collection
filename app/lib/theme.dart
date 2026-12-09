import 'package:material_ui/material_ui.dart';

/// Thème propre à l'app : bleu nuit et or, inspiré de l'encre magique du jeu.
class AppTheme {
  static const night = Color(0xFF14172B);
  static const gold = Color(0xFFE2B04A);

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: gold,
      brightness: Brightness.dark,
      surface: night,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: night,
      cardTheme: const CardThemeData(clipBehavior: Clip.antiAlias),
    );
  }
}
