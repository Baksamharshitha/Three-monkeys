import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Pinterest-inspired Warm Cream, Forest Emerald & Terracotta Coral palette
  static const Color white = Color(0xFFFFFFFF);
  static const Color creamBg = Color(0xFFFFFFFF);
  static const Color warmCream = Color(0xFFFAF2E1);
  static const Color warmSurface = Color(0xFFF6ECDA);
  static const Color border = Color(0xFFEDE4D3);

  static const Color emerald = Color(0xFF2F8563);
  static const Color emeraldDark = Color(0xFF236B4E);
  static const Color emeraldLight = Color(0xFFE7F4EE);

  static const Color coral = Color(0xFFE66E51);
  static const Color coralLight = Color(0xFFFDECE8);

  static const Color charcoal = Color(0xFF1F2421);
  static const Color charcoalCard = Color(0xFF2B312D);
  static const Color textPrimary = Color(0xFF1F2421);
  static const Color textSecondary = Color(0xFF7D827F);

  // Semantic accents harmonized with palette
  static const Color ember = emerald;
  static const Color emberLight = emeraldLight;
  static const Color saffron = coral;

  static const Color vegGreen = Color(0xFF2F8563);
  static const Color vegGreenBg = Color(0xFFE7F4EE);

  static const Color nonVegRed = Color(0xFFE66E51);
  static const Color nonVegRedBg = Color(0xFFFDECE8);

  static const Color gymVegTeal = Color(0xFF1E7866);
  static const Color gymVegBg = Color(0xFFE4F4F0);

  static const Color gymNonVegOrange = Color(0xFFD96443);
  static const Color gymNonVegBg = Color(0xFFFCEDE8);
}

class AppTheme {
  static const String brandTagline = 'Ancient recipes in modern hands';

  static ThemeData buildTheme() {
    final base = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.white,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.emerald,
        primary: AppColors.emerald,
        secondary: AppColors.coral,
        surface: AppColors.white,
      ),
    );
    return base.copyWith(
      textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.warmCream,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.warmCream,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.emerald, width: 1.5),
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
  return 'assets/images/non_veg_chicken.jpg';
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
      return AppColors.emerald;
  }
}
