import 'package:cradle_aegis_ai/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class AppTheme {
  static ThemeData get darkMedical {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: CradleColors.obsidian,
    );

    final inter = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: CradleColors.platinum,
      displayColor: CradleColors.platinum,
    );

    return base.copyWith(
      colorScheme: const ColorScheme(
        brightness: Brightness.dark,
        primary: CradleColors.emerald,
        onPrimary: CradleColors.obsidian,
        secondary: CradleColors.amethyst,
        onSecondary: CradleColors.platinum,
        error: CradleColors.distress,
        onError: CradleColors.platinum,
        surface: CradleColors.anthracite,
        onSurface: CradleColors.platinum,
      ),
      textTheme: inter.copyWith(
        displaySmall: GoogleFonts.inter(
          color: CradleColors.platinum,
          fontSize: 34,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        headlineMedium: GoogleFonts.inter(
          color: CradleColors.platinum,
          fontSize: 26,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        titleLarge: GoogleFonts.inter(
          color: CradleColors.platinum,
          fontSize: 20,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        titleMedium: GoogleFonts.inter(
          color: CradleColors.platinum,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        bodyMedium: GoogleFonts.inter(
          color: CradleColors.slate,
          fontSize: 13,
          height: 1.45,
          letterSpacing: 0,
        ),
        labelLarge: GoogleFonts.inter(
          color: CradleColors.platinum,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: CradleColors.emerald,
        inactiveTrackColor: CradleColors.slate.withValues(alpha: 0.18),
        thumbColor: CradleColors.platinum,
        overlayColor: CradleColors.emerald.withValues(alpha: 0.16),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return CradleColors.emerald;
          }
          return CradleColors.slate;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return CradleColors.emerald.withValues(alpha: 0.28);
          }
          return CradleColors.slate.withValues(alpha: 0.18);
        }),
      ),
    );
  }
}

abstract final class CradleTextStyles {
  static TextStyle telemetry({
    double size = 48,
    Color color = CradleColors.platinum,
    FontWeight weight = FontWeight.w700,
  }) {
    return GoogleFonts.jetBrainsMono(
      color: color,
      fontSize: size,
      fontWeight: weight,
      height: 1,
      letterSpacing: 0,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
