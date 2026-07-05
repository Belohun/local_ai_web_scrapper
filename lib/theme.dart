import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Visual identity sourced from https://stanhandel.pl/ — an industrial steel
/// trader using a custom teal/steel palette with Inter (headings) + Jost (body)
/// variable fonts.
///
/// The app is built on [CupertinoApp]; this class exposes the palette, a
/// [CupertinoThemeData] and a small set of ready-made [TextStyle]s so screens
/// don't need a Material `Theme` ancestor.
class StanHandelTheme {
  StanHandelTheme._();

  // ── Palette ────────────────────────────────────────────────────────────────

  /// Very dark teal — primary text & UI chrome.
  static const Color contrast = Color(0xFF1C2930);

  /// Medium teal — buttons, secondary surfaces.
  static const Color contrast2 = Color(0xFF37505D);

  /// Muted steel blue — captions, placeholders.
  static const Color contrast3 = Color(0xFF96A5B2);

  /// Mid teal — accents, icons.
  static const Color accent = Color(0xFF466577);

  /// Light grey — main scaffold background (--base).
  static const Color base = Color(0xFFEBEBEF);

  /// Slightly darker grey — card / input background (--base-2).
  static const Color base2 = Color(0xFFDCE0E6);

  /// Soft teal-grey — borders, dividers.
  static const Color border = Color(0xFFCBD9E1);

  /// Convenience aliases mirroring the old Material color scheme.
  static const Color primary = contrast2;
  static const Color secondary = accent;
  static const Color error = CupertinoColors.destructiveRed;

  // ── Typography ──────────────────────────────────────────────────────────────

  static TextStyle get navTitle => GoogleFonts.inter(
        color: contrast,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      );

  static TextStyle get navLargeTitle => GoogleFonts.inter(
        color: contrast,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      );

  static TextStyle get body => GoogleFonts.jost(color: contrast, fontSize: 15);

  static TextStyle get bodyMedium =>
      GoogleFonts.jost(color: contrast, fontSize: 14);

  static TextStyle get bodySmall => GoogleFonts.jost(
        color: contrast.withValues(alpha: 0.72),
        fontSize: 12.5,
      );

  static TextStyle get titleMedium => GoogleFonts.inter(
        color: contrast,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get titleSmall => GoogleFonts.inter(
        color: contrast,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get labelLarge => GoogleFonts.inter(
        color: contrast,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      );

  // ── Typography helpers (Material) ──────────────────────────────────────────

  static TextTheme _buildTextTheme() {
    final jost = GoogleFonts.jostTextTheme();
    final inter = GoogleFonts.interTextTheme();
    return jost.copyWith(
      displayLarge: inter.displayLarge,
      displayMedium: inter.displayMedium,
      displaySmall: inter.displaySmall,
      headlineLarge: inter.headlineLarge,
      headlineMedium: inter.headlineMedium,
      headlineSmall: inter.headlineSmall,
      titleLarge: inter.titleLarge,
      titleMedium: inter.titleMedium,
      titleSmall: inter.titleSmall,
    );
  }

  // ── Material theme ──────────────────────────────────────────────────────────

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: contrast2,
      primary: contrast2,
      onPrimary: Colors.white,
      secondary: accent,
      onSecondary: Colors.white,
      surface: Colors.white.withValues(alpha: 0.6),
      onSurface: contrast,
      surfaceTint: Colors.transparent,
    );

    final textTheme = _buildTextTheme().apply(
      bodyColor: contrast,
      displayColor: contrast,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: contrast,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.inter(
          color: contrast,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        iconTheme: const IconThemeData(color: contrast),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white.withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: contrast2,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            letterSpacing: 0.3,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: contrast2,
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: contrast2, width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: contrast2.withValues(alpha: 0.18),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => GoogleFonts.jost(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color:
                states.contains(WidgetState.selected) ? contrast2 : accent,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? contrast2
                : accent.withValues(alpha: 0.8),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.86),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
        ),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
        backgroundColor: Colors.white.withValues(alpha: 0.5),
        shape: const StadiumBorder(),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.6),
        thickness: 1,
        space: 1,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: contrast2,
        foregroundColor: Colors.white,
        elevation: 6,
        shape: StadiumBorder(),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: contrast.withValues(alpha: 0.9),
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
    );
  }

  // ── Cupertino theme ─────────────────────────────────────────────────────────

  static CupertinoThemeData cupertino() {
    return CupertinoThemeData(
      brightness: Brightness.light,
      primaryColor: contrast2,
      // The ambient gradient is painted by `GlassBackground`; keep the scaffold
      // itself transparent so the Liquid Glass can refract it.
      scaffoldBackgroundColor: const Color(0x00000000),
      barBackgroundColor: const Color(0x8CFFFFFF),
      applyThemeToAll: true,
      textTheme: CupertinoTextThemeData(
        primaryColor: contrast2,
        textStyle: body,
        navTitleTextStyle: navTitle,
        navLargeTitleTextStyle: navLargeTitle,
        navActionTextStyle: GoogleFonts.inter(
          color: contrast2,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        tabLabelTextStyle: GoogleFonts.jost(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
