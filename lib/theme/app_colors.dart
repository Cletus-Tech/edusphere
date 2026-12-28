import 'package:flutter/material.dart';

/// Single source of truth for Lenora's green and gold visual identity.
/// Do not introduce new colors outside this file — extend it instead.
class AppColors {
  AppColors._();

  // Brand
  static const Color primaryGreen = Color(0xFF1E5B3C);
  static const Color secondaryGreen = Color(0xFF347A52);
  static const Color accentGold = Color(0xFFD4A72C);
  static const Color highlightGold = Color(0xFFE6C45A);

  // Kept as source-compatible aliases while existing screens migrate to
  // the semantic green/gold token names.
  static const Color primaryBlue = primaryGreen;
  static const Color secondaryIndigo = secondaryGreen;
  static const Color accentGreen = accentGold;
  static const Color highlightOrange = highlightGold;

  // Surfaces
  static const Color backgroundLight = Color(0xFFF8FAFC);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkSurface = Color(0xFF1E293B);

  // Text
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textPrimaryDark = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textSecondaryDark = Color(0xFF94A3B8);

  // Status
  static const Color error = Color(0xFFEF4444);
  static const Color success = Color(0xFF22C55E);

  // Gradients (splash / welcome hero)
  static const LinearGradient splashGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryGreen, secondaryGreen],
  );

  static const LinearGradient darkSplashGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0F172A), Color(0xFF173B2A), primaryGreen],
  );

  // Category chip accents, cycled through for cards/icons
  static const List<Color> categoryAccents = [
    primaryGreen,
    secondaryGreen,
    accentGold,
    highlightGold,
  ];
}
