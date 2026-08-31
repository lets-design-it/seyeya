import 'package:flutter/material.dart';

class HotelTheme {
  static bool _isDarkMode = false;
  static bool get isDarkMode => _isDarkMode;
  static set isDarkMode(bool val) {
    _isDarkMode = val;
  }

  // Dynamic getters for colors based on theme
  static Color get backgroundDark =>
    _isDarkMode
        ? const Color(0xFF171717)
        : const Color(0xFFF8F7F4);

static Color get backgroundCards =>
    _isDarkMode
        ? const Color(0xFF232323)
        : Colors.white;

static Color get primaryGold =>
    const Color(0xFFC8A95B);

static Color get goldAccent =>
    const Color(0xFFD8BB72);

static Color get goldDark =>
    const Color(0xFF8B5E3C);

static Color get accentOrange =>
    const Color(0xFFC96A39);

static Color get success =>
    const Color(0xFF22C55E);

static Color get textPrimary =>
    _isDarkMode
        ? Colors.white
        : const Color(0xFF1C1C1C);

static Color get textSecondary =>
    _isDarkMode
        ? const Color(0xFFD9D9D9)
        : const Color(0xFF555555);

static Color get textMuted =>
    _isDarkMode
        ? const Color(0xFF9E9E9E)
        : const Color(0xFF8A8A8A);
  // Custom Card colors (glass effect)
  static Color get glassBg =>
    _isDarkMode
        ? Colors.white.withOpacity(.06)
        : Colors.white.withOpacity(.90);

static Color get glassBorder =>
    _isDarkMode
        ? Colors.white.withOpacity(.10)
        : const Color(0xFFE8E6E1);
  // Gradients
  static LinearGradient get bgGradient => _isDarkMode
    ? const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF232323),
          Color(0xFF1B1B1B),
          Color(0xFF171717),
        ],
      )
    : const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFF8F7F4),
          Color(0xFFF2EFE8),
          Color(0xFFEAE5DB),
        ],
      );

  static LinearGradient get goldGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFC8A95B),
      Color(0xFF8B5E3C),
    ],
  );

  static LinearGradient get glassGradient => _isDarkMode
    ? LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withOpacity(.06),
          Colors.white.withOpacity(.03),
        ],
      )
    : const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white,
          Color(0xFFF8F7F4),
        ],
      );

  static LinearGradient get orangeGradient => const LinearGradient(
    colors: [
      Color(0xFFFF8C69),
      Color(0xFFFF523B),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Box Decorations
  static BoxDecoration glassDecoration({double radius = 16.0}) {
    return BoxDecoration(
      color: glassBg,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: glassBorder, width: 1.0),
    );
  }

  static BoxDecoration solidCardDecoration({double radius = 16.0}) {
    return BoxDecoration(
      color: backgroundCards,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: _isDarkMode ? const Color(0xFF333333) : const Color(0xFFE5E7EB), width: 1.0),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(_isDarkMode ? .30 : .06),
          blurRadius: 24,
          spreadRadius: -2,
          offset: const Offset(0,12),
        )
      ],
    );
  }

  // Theme Data Builder
  static ThemeData get themeData {
    return _isDarkMode ? _darkTheme : _lightTheme;
  }

  static ThemeData get _darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF171717),
      primaryColor: primaryGold,
      colorScheme: ColorScheme.dark(
        primary: primaryGold,
        secondary: goldAccent,
        surface: Color(0xFF232323),
      ),
      fontFamily: 'Inter',
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Color(0xFFFFFFFF), letterSpacing: -0.5),
        headlineLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFFFFFFFF)),
        headlineMedium: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Color(0xFFFFFFFF)),
        titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Color(0xFFFFFFFF)),
        bodyLarge: TextStyle(fontSize: 16, color: Color(0xFFFFFFFF)),
        bodyMedium: TextStyle(fontSize: 14, color: Color(0xFFCCCCCC)),
        bodySmall: TextStyle(fontSize: 12, color: Color(0xFF888888)),
      ),
      iconTheme: IconThemeData(color: primaryGold),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFFFFFFFF)),
      ),
    );
  }

  static ThemeData get _lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF8F7F4),
      primaryColor: primaryGold,
      colorScheme: ColorScheme.light(
        primary: primaryGold,
        secondary: goldAccent,
        surface: Colors.white,
      ),
      fontFamily: 'Roboto',
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Color(0xFF111827), letterSpacing: -0.5),
        headlineLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
        headlineMedium: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
        titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
        bodyLarge: TextStyle(fontSize: 16, color: Color(0xFF111827)),
        bodyMedium: TextStyle(fontSize: 14, color: Color(0xFF6B7280)),
        bodySmall: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
      ),
      iconTheme: IconThemeData(color: primaryGold),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
        iconTheme: IconThemeData(color: Color(0xFF111827)),
      ),
    );
  }
}

// ============================================================================
// LUXURY DESIGN TOKENS (Deep Obsidian Main Theme)
// ============================================================================
class LuxuryTheme {
  static const Color background = Color(0xFF0F172A); // Deep Obsidian
  static const Color surface = Color(0xFF1E293B);    // Elevated Slate
  static const Color surfaceLight = Color(0xFF334155);
  static const Color primaryGold = Color(0xFFD4AF37); // Luxury Warm Gold
  static const Color accentEmerald = Color(0xFF10B981);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color borderLight = Color(0x1AFFFFFF);

  static const TextStyle titleLarge = TextStyle(
    color: textPrimary,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  );

  static const TextStyle titleMedium = TextStyle(
    color: textPrimary,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
  );

  static const TextStyle bodySmall = TextStyle(
    color: textMuted,
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );
}
