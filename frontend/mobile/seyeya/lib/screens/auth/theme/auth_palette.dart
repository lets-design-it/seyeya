import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Single source of truth for the Seyeya Courts auth screen palette.
abstract final class AuthPalette {
  const AuthPalette._();

  // Gold / metallic accents
  static const gold = Color(0xFFC8A95B);
  static const goldSoft = Color(0x66C8A95B); // ~0.4 alpha

  // Inks (dark surfaces)
  static const ink = Color(0xFF070E0A);
  static const inkSoft = Color(0xFF0C140F);
  static const inkSheet = Color(0xF209110C);
  static const inkOverlay = Color(0xE60E1712);
  static const inkButton = Color(0xEE0B140E);

  // Warm neutrals
  static const ivory = Color(0xFFFAF7F2);
  static const ivoryDim = Color(0xFFD4CCBF);
  static const ivoryFaint = Color(0xFFDDD5C7);
  static const muted = Color(0xFF888274);
  static const mutedWarm = Color(0xFF968F80);

  // Semantic
  static const danger = Color(0xFFE57373);
  static const dangerText = Color(0xFFF87171);
  static const success = Color(0xFF22C55E);

  // Consistent white alphas (three tiers only)
  static Color hairline = Colors.white.withValues(alpha: 0.12);
  static Color fill = Colors.white.withValues(alpha: 0.06);
  static Color textMuted = Colors.white.withValues(alpha: 0.45);
}

/// Memoized text styles — one constructor call per style per app life.
abstract final class AuthType {
  const AuthType._();

  static final label = GoogleFonts.montserrat(
    color: AuthPalette.gold,
    fontSize: 9.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.8,
  );

  static final fieldInput = const TextStyle(
    color: Color(0xFFF7F5F0),
    fontSize: 14,
    fontWeight: FontWeight.w500,
  );

  static final fieldHint = TextStyle(
    color: Colors.white.withValues(alpha: 0.28),
    fontSize: 13,
  );

  static final errorText = const TextStyle(
    color: AuthPalette.dangerText,
    fontSize: 11,
    fontWeight: FontWeight.w500,
  );

  static final heroTitle = GoogleFonts.cormorantGaramond(
    color: AuthPalette.ivory,
    fontSize: 42,
    fontWeight: FontWeight.w600,
    height: 1.1,
    letterSpacing: 1.0,
  );

  static final heroTagline = GoogleFonts.cormorantGaramond(
    fontStyle: FontStyle.italic,
    color: AuthPalette.ivoryDim,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.3,
  );

  static final capsuleWeather = GoogleFonts.montserrat(
    color: const Color(0xFFF2ECE1),
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
  );

  static final capsuleTagline = GoogleFonts.montserrat(
    color: AuthPalette.ivoryFaint,
    fontSize: 9,
    fontWeight: FontWeight.w600,
    letterSpacing: 2.2,
  );

  static final signInLabel = GoogleFonts.montserrat(
    color: AuthPalette.gold,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 2.2,
  );

  static final secondaryLink = GoogleFonts.montserrat(
    color: const Color(0xFFDCD4C5),
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.8,
  );

  static final sheetTitle = GoogleFonts.cormorantGaramond(
    color: AuthPalette.ivory,
    fontSize: 21,
    fontWeight: FontWeight.bold,
    letterSpacing: 0.4,
  );

  static final sheetSubtitle = GoogleFonts.montserrat(
    color: AuthPalette.muted,
    fontSize: 11,
  );

  static final sheetFieldLink = GoogleFonts.montserrat(
    color: AuthPalette.gold,
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
  );

  static final sheetBody = GoogleFonts.montserrat(
    color: Colors.white.withValues(alpha: 0.6),
    fontSize: 12,
  );

  static final sheetDivider = GoogleFonts.montserrat(
    color: Colors.white.withValues(alpha: 0.35),
    fontSize: 9,
    fontWeight: FontWeight.bold,
    letterSpacing: 1.0,
  );

  static final loadingMessage = GoogleFonts.montserrat(
    color: AuthPalette.ivory,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
  );
}