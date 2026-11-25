import 'package:flutter/material.dart';

/// Responsive breakpoints based on logical screen width.
class AppBreakpoints {
  AppBreakpoints._();
  static const double mobile = 600;
  static const double tablet = 1024;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < mobile;
  static bool isTablet(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return w >= mobile && w < tablet;
  }
  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tablet;
}

/// 4px-based spacing scale: 4, 8, 12, 16, 20, 24, 32.
class AppSpacing {
  AppSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

/// Prime Choice design system colour palette.
class AppColors {
  AppColors._();

  // Brand & Surfaces
  static const primary = Color(0xFF087443);
  static const darkForest = Color(0xFF102D23);
  static const secondaryGreen = Color(0xFF15945F);
  static const lightGreenBg = Color(0xFFEAF5EF);
  static const background = Color(0xFFF5F7F6);
  static const backgroundAlt = Color(0xFFEEF3F0);
  static const cardBg = Color(0xFFFFFFFF);

  // Typography & Borders
  static const ink = Color(0xFF17251F);
  static const muted = Color(0xFF6B7871);
  static const border = Color(0xFFE2E8E4);
  static const borderLight = Color(0xFFEDF1EE);

  // Semantic
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFD97706);
  static const error = Color(0xFFDC2626);
  static const info = Color(0xFF2563EB);

  // Department Accents
  static const grocery = Color(0xFF087443);
  static const butchery = Color(0xFFB56B50);
  static const butcheryRose = Color(0xFFDC2626);

  // Sidebar / Drawer
  static const sidebarBg = Color(0xFF102D23);
  static const sidebarText = Color(0xFFD1DDD7);
  static const sidebarMuted = Color(0xFF93A89E);
  static const sidebarHover = Color(0xFFB3C4BC);
  static const sidebarActive = Color(0xFF087443);

  // Legacy aliases for compatibility
  static const primaryDeep = darkForest;
  static const primaryDark = Color(0xFF075D36);
  static const primaryDarkest = Color(0xFF03361E);

  // Category Accents
  static const catGrains = Color(0xFF087443);
  static const catBakery = Color(0xFFD97706);
  static const catOils = Color(0xFFCA8A04);
  static const catDairy = Color(0xFF0284C7);
  static const catCanned = Color(0xFF4F46E5);
  static const catBeverages = Color(0xFF0D9488);
  static const catHousehold = Color(0xFF7C3AED);
  static const catBeef = Color(0xFFDC2626);
  static const catChicken = Color(0xFFEA580C);
  static const catPork = Color(0xFFDB2777);
  static const catLamb = Color(0xFFB91C1C);
  static const catProcessed = Color(0xFF475569);

  static Color categoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'grains':
      case 'grains & staples':
        return catGrains;
      case 'bakery':
        return catBakery;
      case 'oils':
      case 'oils & fats':
        return catOils;
      case 'dairy':
        return catDairy;
      case 'canned':
      case 'canned goods':
        return catCanned;
      case 'beverages':
        return catBeverages;
      case 'household':
        return catHousehold;
      case 'beef':
        return catBeef;
      case 'chicken':
      case 'poultry':
        return catChicken;
      case 'pork':
        return catPork;
      case 'lamb':
        return catLamb;
      case 'processed':
      case 'processed meats':
        return catProcessed;
      default:
        return muted;
    }
  }
}

/// Consistent typography helpers with tabular figures for financial data.
class AppText {
  AppText._();

  static const TextStyle pageTitle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    letterSpacing: -0.4,
    height: 1.2,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    letterSpacing: -0.2,
    height: 1.25,
  );

  static const TextStyle cardValue = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
    letterSpacing: -0.3,
    height: 1.15,
  );

  static const TextStyle money = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.ink,
    height: 1.45,
  );

  static const TextStyle bodyMuted = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.muted,
    height: 1.4,
  );

  static const TextStyle label = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.muted,
  );

  static const TextStyle microLabel = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: AppColors.muted,
    letterSpacing: 0.4,
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          surface: AppColors.background,
          error: AppColors.error,
          onPrimary: Colors.white,
          onSurface: AppColors.ink,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.ink,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide:
                const BorderSide(color: AppColors.primary, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.error),
          ),
          hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
          labelStyle: const TextStyle(
            color: AppColors.muted,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.ink,
            backgroundColor: Colors.white,
            side: const BorderSide(color: AppColors.border),
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            minimumSize: const Size(0, 40),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
        cardTheme: CardThemeData(
          color: AppColors.cardBg,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.border),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: AppColors.borderLight,
          thickness: 1,
          space: 1,
        ),
        chipTheme: ChipThemeData(
          backgroundColor: Colors.white,
          selectedColor: AppColors.primary,
          labelStyle: const TextStyle(
            color: AppColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          secondaryLabelStyle: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.border),
          ),
          showCheckmark: false,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      );
}
