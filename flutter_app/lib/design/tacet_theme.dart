import 'package:flutter/material.dart';

/// Source tokens: src/app/globals.css and src/app/home-page.css at baseline.
abstract final class TacetTokens {
  static const background = Color(0xff090b0f);
  static const surface = Color(0xff12161d);
  static const raised = Color(0xff181e27);
  static const deep = Color(0xff0b1117);
  static const panel = Color(0xff10161c);
  static const border = Color(0xff252d38);
  static const borderStrong = Color(0xff35485a);
  static const text = Color(0xfff2f5f8);
  static const muted = Color(0xffb4c0cb);
  static const accent = Color(0xff76e4df);
  static const accentBright = Color(0xff8cece4);
  static const accentSoft = Color(0xff1b3538);
  static const accentMuted = Color(0xff9ec7d7);
  static const success = Color(0xff76d8bd);
  static const attention = Color(0xffe5ba70);
  static const error = Color(0xfff19a9a);
  static const gold = Color(0xffe2ce91);
  static const silver = Color(0xffbecbd9);
  static const bronze = Color(0xffcea78c);
  static const s1 = 8.0;
  static const s2 = 16.0;
  static const s3 = 24.0;
  static const s4 = 32.0;
  static const s5 = 48.0;
  static const phone = 600.0;
  static const desktop = 1024.0;
  static const contentMax = 1320.0;
  static const panelRadius = 20.0;
  static const controlRadius = 10.0;
  static const transition = Duration(milliseconds: 180);
  static const panelGradient = LinearGradient(
    begin: Alignment.topLeft, end: Alignment.bottomRight,
    colors: [Color(0xff171c24), Color(0xff10141a)],
  );
}

abstract final class TacetTheme {
  static ThemeData dark() {
    const t = TextTheme(
      displaySmall: TextStyle(fontSize: 48, height: 1.07, fontWeight: FontWeight.w800, letterSpacing: -1.8),
      headlineMedium: TextStyle(fontSize: 32, height: 1.13, fontWeight: FontWeight.w800, letterSpacing: -.8),
      headlineSmall: TextStyle(fontSize: 24, height: 1.25, fontWeight: FontWeight.w700),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(fontSize: 15, height: 1.65),
      bodyMedium: TextStyle(fontSize: 14, height: 1.55),
      bodySmall: TextStyle(fontSize: 13, height: 1.45, color: TacetTokens.muted),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: TacetTokens.accent, onPrimary: Color(0xff071014),
        surface: TacetTokens.surface, onSurface: TacetTokens.text,
        secondary: TacetTokens.accentMuted, error: TacetTokens.error,
        outline: TacetTokens.borderStrong,
      ),
      scaffoldBackgroundColor: TacetTokens.background,
      fontFamily: 'Arial',
      fontFamilyFallback: const ['Helvetica', 'Roboto', 'sans-serif'],
      textTheme: t.apply(bodyColor: TacetTokens.text, displayColor: TacetTokens.text),
      dividerColor: TacetTokens.border,
      focusColor: TacetTokens.accentSoft,
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        backgroundColor: TacetTokens.accent, foregroundColor: const Color(0xff071014),
        minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TacetTokens.controlRadius)),
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        foregroundColor: TacetTokens.accentBright,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: TacetTokens.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TacetTokens.controlRadius)),
      )),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(
        foregroundColor: TacetTokens.accentBright, minimumSize: const Size(44, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      )),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: TacetTokens.deep,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: TacetTokens.borderStrong)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: TacetTokens.borderStrong)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: TacetTokens.accentBright, width: 2)),
      ),
    );
  }
}
