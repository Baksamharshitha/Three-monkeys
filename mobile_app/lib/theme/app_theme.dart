import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Three Monkeys Royal Navy Blue + Cream + Saffron Amber Palette (from logo & blue screens)
  static const Color white = Color(0xFFFFFFFF);
  static const Color creamBg = Color(0xFFF6F8FC);
  static const Color loginCream = Color(0xFFF7F2E7);
  static const Color warmCream = Color(0xFFEAF1FB);
  static const Color cardParchment = Color(0xFFFDFBF7);
  static const Color warmSurface = Color(0xFFE3ECFA);
  static const Color border = Color(0xFFD5E2F4);

  static const Color navyDeep = Color(0xFF06234F);
  static const Color royalBlue = Color(0xFF0B4394);
  static const Color brightBlue = Color(0xFF1D63DC);
  static const Color skyLight = Color(0xFFE8F0FE);

  static const Color ctaOrange = Color(0xFFEC6A23);
  static const Color amber = Color(0xFFF59E0B);
  static const Color amberDark = Color(0xFFD97706);
  static const Color amberLight = Color(0xFFFEF3C7);

  static const Color charcoal = Color(0xFF091E42);
  static const Color charcoalCard = Color(0xFF102A56);
  static const Color textPrimary = Color(0xFF091E42);
  static const Color textSecondary = Color(0xFF526585);

  // Aliases kept harmonized with the Royal Blue theme
  static const Color emerald = royalBlue;
  static const Color emeraldDark = navyDeep;
  static const Color emeraldLight = skyLight;
  static const Color terracotta = brightBlue;
  static const Color coral = amberDark;
  static const Color coralLight = amberLight;
  static const Color ember = brightBlue;
  static const Color emberLight = skyLight;
  static const Color saffron = amber;

  // Dietary / category badge tones harmonized with blue UI
  static const Color vegGreen = Color(0xFF15803D);
  static const Color vegGreenBg = Color(0xFFE8F6EE);

  static const Color nonVegRed = Color(0xFFD95338);
  static const Color nonVegRedBg = Color(0xFFFDECE8);

  static const Color gymVegTeal = Color(0xFF0E7490);
  static const Color gymVegBg = Color(0xFFE6F6FA);

  static const Color gymNonVegOrange = Color(0xFF1D4ED8);
  static const Color gymNonVegBg = Color(0xFFE8EFFD);
}

class AppTheme {
  static const String brandTagline = 'Ancient recipes in modern hands';

  static ThemeData buildTheme() {
    final base = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.creamBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.royalBlue,
        primary: AppColors.royalBlue,
        secondary: AppColors.amber,
        surface: AppColors.white,
      ),
    );
    return base.copyWith(
      textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.creamBg,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.brightBlue, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      ),
    );
  }
}

String categoryLabel(String category) {
  switch (category) {
    case 'veg':
      return 'Pure Veg';
    case 'non_veg':
      return 'Non-Veg';
    case 'gym_veg':
      return 'Gym Veg';
    case 'gym_non_veg':
      return 'Gym Non-Veg';
    default:
      return category;
  }
}

String nonVegLabel(String nonVegType) {
  switch (nonVegType) {
    case 'chicken':
      return 'Chicken';
    case 'fish':
      return 'Fresh Fish';
    case 'eggs':
      return 'Farm Eggs';
    default:
      return '';
  }
}

String imageAssetForMenu(String category, String nonVegType) {
  if (category == 'veg') return 'assets/images/veg_thali.jpg';
  if (category == 'gym_veg') return 'assets/images/gym_veg.jpg';
  if (category == 'gym_non_veg') {
    if (nonVegType == 'fish') return 'assets/images/non_veg_fish.jpg';
    if (nonVegType == 'eggs') return 'assets/images/non_veg_eggs.jpg';
    return 'assets/images/gym_non_veg.jpg';
  }
  if (nonVegType == 'fish') return 'assets/images/non_veg_fish.jpg';
  if (nonVegType == 'eggs') return 'assets/images/non_veg_eggs.jpg';
  return 'assets/images/non_veg_thali.jpg';
}

String imageAssetForBannerKey(String imageUrl) {
  switch (imageUrl) {
    case 'asset:non_veg_thali':
      return 'assets/images/non_veg_thali.jpg';
    case 'asset:gym_veg':
      return 'assets/images/gym_veg.jpg';
    case 'asset:gym_non_veg':
      return 'assets/images/gym_non_veg.jpg';
    case 'asset:veg_thali':
    default:
      return 'assets/images/veg_thali.jpg';
  }
}

Color categoryColor(String category) {
  switch (category) {
    case 'veg':
      return AppColors.vegGreen;
    case 'non_veg':
      return AppColors.nonVegRed;
    case 'gym_veg':
      return AppColors.gymVegTeal;
    case 'gym_non_veg':
      return AppColors.gymNonVegOrange;
    default:
      return AppColors.royalBlue;
  }
}
