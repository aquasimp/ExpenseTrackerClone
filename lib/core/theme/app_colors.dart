import 'package:material_ui/material_ui.dart';

/// Design tokens sampled directly from the reference screenshots.
abstract final class AppColors {
  // Core surfaces
  static const Color scaffoldBg = Color(0xFF121619);
  static const Color cardBg = Color(0xFF1E2128);
  static const Color donutCardBg = Color(0xFF1A1D22);
  static const Color surfaceElevated = Color(0xFF252932);
  static const Color surfaceSubtle = Color(0xFF18191D);
  static const Color cardBorder = Color(0xFF2A2E37);
  static const Color navBorder = Color(0xFF2B2E35);

  // Text
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9EA2AA);
  static const Color textSubtle = Color(0xFF8D95A3);
  static const Color textHint = Color(0xFF959CAB);

  // Buttons & controls
  static const Color primaryButtonBg = Color(0xFFFFFFFF);
  static const Color primaryButtonFg = Color(0xFF121619);
  static const Color pillActive = Color(0xFF2B2F3A);

  // Semantic amounts
  static const Color expense = Color(0xFFFF8888);
  static const Color income = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);

  // Category donut palette (SS6)
  static const Color catTerracotta = Color(0xFFA0583F);
  static const Color catAmber = Color(0xFFA8661E);
  static const Color catBlue = Color(0xFF2F86B5);
  static const Color catDarkTeal = Color(0xFF2F5A5A);
  static const Color catCrimson = Color(0xFF8B2E3C);
  static const Color catGreen = Color(0xFF4C8A4F);
  static const Color catPurple = Color(0xFF5B3F8F);

  static const List<Color> categoryPalette = [
    catAmber,
    catGreen,
    catBlue,
    catDarkTeal,
    catCrimson,
    catTerracotta,
    catPurple,
    Color(0xFF3B82F6),
    Color(0xFF10B981),
    Color(0xFFEC4899),
    Color(0xFFF59E0B),
    Color(0xFF64748B),
  ];

  // More screen tile accents (SS2)
  static const Color accentTransactions = Color(0xFF3B82F6);
  static const Color accentScheduled = Color(0xFF2DD4DF);
  static const Color accentBudgets = Color(0xFFFA6382);
  static const Color accentCategories = Color(0xFF27D18A);
  static const Color accentTags = Color(0xFF6FCBD8);
  static const Color accentLending = Color(0xFFF59E0B);
  static const Color accentCash = Color(0xFF52B058);

  // Bottom bar
  static const Color navActive = Color(0xFF78F5D1);
  static const Color navInactive = Color(0xFF979FAC);

  // Logo native backdrop
  static const Color logoBg = Color(0xFF10161F);
}
