import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// App color palette — "Indigo Studio + Amber"
/// Vibrant, premium aesthetic for a modern project management tool.
/// Indigo primary brings energy and personality; amber accent stays warm
/// and memorable; slate ink keeps text legible and professional.
class AppColors {
  AppColors._();

  // ── Light theme ──────────────────────────────────────────────────────────

  // Primary: vivid indigo — energetic and modern (used for buttons, accents)
  static const Color _indigo700 = Color(0xFF4338CA);
  static const Color _indigo600 = Color(0xFF4F46E5);
  static const Color _indigo100 = Color(0xFFE0E7FF);
  static const Color _indigo50  = Color(0xFFEEF2FF);

  // Slate ink scale — for text, borders, dividers
  static const Color _slate900 = Color(0xFF0F172A);
  static const Color _slate600 = Color(0xFF475569);
  static const Color _slate400 = Color(0xFF94A3B8);
  static const Color _slate200 = Color(0xFFE2E8F0);
  static const Color _slate50  = Color(0xFFF8FAFC);

  // Backgrounds — soft cool-tinted off-white that pairs with indigo
  static const Color _bgLight    = Color(0xFFF7F8FC);
  static const Color _surfaceLight = Color(0xFFFFFFFF);
  static const Color _cardLight  = Color(0xFFFFFFFF);

  // Accent: warm amber — distinctive and memorable
  static const Color _amber500  = Color(0xFFF59E0B);
  static const Color _amber400  = Color(0xFFFBBF24);
  static const Color _amber100  = Color(0xFFFEF3C7);

  // Status / semantic
  static const Color _emerald500 = Color(0xFF10B981);
  static const Color _emerald100 = Color(0xFFD1FAE5);
  static const Color _rose500    = Color(0xFFF43F5E);
  static const Color _rose100    = Color(0xFFFFE4E6);
  static const Color _violet500  = Color(0xFF8B5CF6);
  static const Color _violet100  = Color(0xFFEDE9FE);

  // Chart palette
  static const Color chartTaskBar    = Color(0xFF6366F1); // indigo
  static const Color chartMilestone   = Color(0xFFF43F5E); // rose — distinct from task bars
  static const Color chartWeekend     = Color(0xFFF1F5F9);
  static const Color chartToday       = Color(0xFFFFF7ED);
  static const Color chartGridLine    = Color(0xFFE2E8F0);
  static const Color chartHeaderBg    = Color(0xFFF8FAFC);
  static const Color chartLabelBg     = Color(0xFFFAFAF8);
  static const Color chartDayOff      = Color(0xFFE0E7FF);
  static const Color chartCritical    = Color(0xFFEF4444);
  static const Color chartBarHover    = Color(0xFF4F46E5);
  static const Color chartComplete    = Color(0xFF10B981); // emerald green
  static const Color chartCompleteDark = Color(0xFF34D399);
  static const Color chartProgress    = Color(0xFF10B981); // progress fill
  static const Color chartProgressDark = Color(0xFF34D399);

  // ── Dark theme ───────────────────────────────────────────────────────────

  // Backgrounds — deep warm charcoal
  static const Color _bgDark     = Color(0xFF0F0F0E);
  static const Color _surfaceDark = Color(0xFF1A1A18);
  static const Color _cardDark   = Color(0xFF222220);

  // Slate scale for dark surfaces
  static const Color _darkSlate800 = Color(0xFF1E293B);
  static const Color _darkSlate400 = Color(0xFF94A3B8);
  static const Color _darkSlate100 = Color(0xFFE2E8F0);

  // Chart palette (dark mode — slightly muted)
  static const Color chartTaskBarDark    = Color(0xFF818CF8); // lighter indigo
  static const Color chartMilestoneDark   = Color(0xFFFB7185); // rose-400
  static const Color chartWeekendDark     = Color(0xFF1A1A18);
  static const Color chartTodayDark      = Color(0xFF1C1917);
  static const Color chartGridLineDark   = Color(0xFF2A2A26);
  static const Color chartHeaderBgDark   = Color(0xFF141412);
  static const Color chartLabelBgDark     = Color(0xFF1A1A18);
  static const Color chartDayOffDark      = Color(0xFF312E81);
  static const Color chartCriticalDark    = Color(0xFFF87171);

  // ── Semantic colors (same in both themes) ────────────────────────────────
  static const Color success     = _emerald500;
  static const Color successLight = _emerald100;
  static const Color warning     = _amber500;
  static const Color warningLight = _amber100;
  static const Color error       = _rose500;
  static const Color errorLight  = _rose100;
  static const Color info       = _violet500;
  static const Color infoLight  = _violet100;

  // ── Chart context accessors ───────────────────────────────────────────────
  static Color chartBar(bool isDark)      => isDark ? chartTaskBarDark : chartTaskBar;
  static Color chartMilestoneColor(bool isDark) => isDark ? chartMilestoneDark : chartMilestone;
  static Color chartWeekendColor(bool isDark)   => isDark ? chartWeekendDark   : chartWeekend;
  static Color chartTodayColor(bool isDark)     => isDark ? chartTodayDark     : chartToday;
  static Color chartGridColor(bool isDark)      => isDark ? chartGridLineDark  : chartGridLine;
  static Color chartHeaderColor(bool isDark)    => isDark ? chartHeaderBgDark  : chartHeaderBg;
  static Color chartLabelColor(bool isDark)     => isDark ? chartLabelBgDark   : chartLabelBg;
  static Color chartDayOffColor(bool isDark)    => isDark ? chartDayOffDark    : chartDayOff;
  static Color chartCriticalColor(bool isDark)  => isDark ? chartCriticalDark  : chartCritical;
  static Color chartCompleteColor(bool isDark)  => isDark ? chartCompleteDark  : chartComplete;
  static Color chartProgressColor(bool isDark)  => isDark ? chartProgressDark  : chartProgress;
}

/// Typography — Plus Jakarta Sans (via google_fonts)
/// A distinctive, modern sans-serif with character.
class AppTypography {
  AppTypography._();

  static TextTheme get textTheme {
    return GoogleFonts.plusJakartaSansTextTheme();
  }

  static TextTheme textThemeWith(ColorScheme cs) {
    return GoogleFonts.plusJakartaSansTextTheme(
      TextTheme(
        displayLarge:  TextStyle(fontSize: 57, fontWeight: FontWeight.w400, letterSpacing: -0.25, color: cs.onSurface),
        displayMedium: TextStyle(fontSize: 45, fontWeight: FontWeight.w400, color: cs.onSurface),
        displaySmall:  TextStyle(fontSize: 36, fontWeight: FontWeight.w400, color: cs.onSurface),
        headlineLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: cs.onSurface),
        headlineMedium:TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: cs.onSurface),
        headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: cs.onSurface),
        titleLarge:    TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: cs.onSurface),
        titleMedium:   TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.15, color: cs.onSurface),
        titleSmall:    TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.10, color: cs.onSurface),
        bodyLarge:     TextStyle(fontSize: 16, fontWeight: FontWeight.w400, letterSpacing: 0.5, color: cs.onSurface),
        bodyMedium:    TextStyle(fontSize: 14, fontWeight: FontWeight.w400, letterSpacing: 0.25, color: cs.onSurface),
        bodySmall:     TextStyle(fontSize: 12, fontWeight: FontWeight.w400, letterSpacing: 0.4, color: cs.onSurfaceVariant),
        labelLarge:    TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.1, color: cs.onSurface),
        labelMedium:   TextStyle(fontSize: 12, fontWeight: FontWeight.w500, letterSpacing: 0.5, color: cs.onSurface),
        labelSmall:    TextStyle(fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.5, color: cs.onSurfaceVariant),
      ),
    );
  }
}

/// Light theme
ThemeData buildLightTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors._indigo600,
    brightness: Brightness.light,
    surface: AppColors._surfaceLight,
    primary: AppColors._indigo600,
    onPrimary: Colors.white,
    primaryContainer: AppColors._indigo100,
    onPrimaryContainer: AppColors._indigo700,
    secondary: AppColors._amber500,
    tertiary: AppColors._violet500,
    error: AppColors._rose500,
  );

  final textTheme = AppTypography.textThemeWith(colorScheme);

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: AppColors._bgLight,
    appBarTheme: AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 1,
      backgroundColor: AppColors._surfaceLight,
      foregroundColor: AppColors._slate900,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: AppColors._slate900,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: AppColors._cardLight,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors._slate200.withValues(alpha: 0.8)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors._indigo600,
      foregroundColor: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors._indigo600,
      unselectedLabelColor: AppColors._slate400,
      indicatorSize: TabBarIndicatorSize.label,
      indicator: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: AppColors._indigo600,
            width: 2.5,
          ),
        ),
      ),
      labelStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      unselectedLabelStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w500),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors._indigo50,
      labelStyle: textTheme.labelSmall?.copyWith(color: AppColors._indigo700),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors._slate50,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors._slate200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors._slate200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors._indigo600, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    dividerTheme: DividerThemeData(
      color: AppColors._slate200.withValues(alpha: 0.6),
      thickness: 1,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors._cardLight,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors._cardLight,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearTrackColor: AppColors._indigo50,
      color: AppColors._indigo600,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    iconTheme: IconThemeData(color: AppColors._slate600, size: 22),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors._indigo600,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors._indigo600,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: AppColors._indigo100),
        textStyle: textTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors._indigo600,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: textTheme.labelMedium,
      ),
    ),
  );
}

/// Dark theme
ThemeData buildDarkTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF818CF8), // indigo-400
    brightness: Brightness.dark,
    surface: AppColors._surfaceDark,
    primary: const Color(0xFF818CF8),
    secondary: AppColors._amber400,
    tertiary: const Color(0xFFC084FC),
    error: const Color(0xFFF87171),
  );

  final textTheme = AppTypography.textThemeWith(colorScheme);

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: AppColors._bgDark,
    appBarTheme: AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 1,
      backgroundColor: AppColors._bgDark,
      foregroundColor: AppColors._darkSlate100,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: AppColors._darkSlate100,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: AppColors._cardDark,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: const Color(0xFF818CF8),
      foregroundColor: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: AppColors._darkSlate400,
      indicatorSize: TabBarIndicatorSize.label,
      indicator: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: AppColors._amber400,
            width: 2.5,
          ),
        ),
      ),
      labelStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      unselectedLabelStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w500),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors._darkSlate800,
      labelStyle: textTheme.labelSmall?.copyWith(color: AppColors._darkSlate100),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors._surfaceDark,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: const Color(0xFF818CF8), width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    dividerTheme: DividerThemeData(
      color: Colors.white.withValues(alpha: 0.06),
      thickness: 1,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors._cardDark,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors._cardDark,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearTrackColor: AppColors._darkSlate800,
      color: const Color(0xFF818CF8),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    iconTheme: IconThemeData(color: AppColors._darkSlate400, size: 22),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF818CF8),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors._darkSlate100,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xFF818CF8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: textTheme.labelMedium,
      ),
    ),
  );
}
