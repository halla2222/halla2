import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class C {
  static const ink = Color(0xFF141414);
  static const bg = Color(0xFFF2EBDF);
  static const card = Colors.white;
  static const soft = Color(0xFFEAE1D2);
  static const line = Color(0xFFE2D8C8);
  static const line2 = Color(0xFFD9CDB9);
  static const muted = Color(0xFF6B6358);
  static const gold = Color(0xFF8C6B36);
  static const goldLight = Color(0xFFE2C98F);
  static const goldSoft = Color(0xFFEFE3CC);
  static const dark2 = Color(0xFF232120);
  static const ok = Color(0xFF17623D);
  static const okBg = Color(0xFFE3F1E8);
  static const no = Color(0xFF8F2C1C);
  static const noBg = Color(0xFFF6E3DE);
}

TextStyle serif(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
    GoogleFonts.playfairDisplay(fontSize: size, fontWeight: w, color: color ?? C.ink, height: 1.15);

ThemeData buildTheme() {
  final base = ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: C.gold, surface: C.bg, primary: C.ink));
  final text = base.textTheme.apply(fontFamily: GoogleFonts.inter().fontFamily, bodyColor: C.ink, displayColor: C.ink);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    textTheme: text,
    appBarTheme: AppBarTheme(backgroundColor: C.bg, foregroundColor: C.ink, elevation: 0, scrolledUnderElevation: 0,
        titleTextStyle: serif(21, w: FontWeight.w600), centerTitle: false),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        backgroundColor: C.ink, foregroundColor: C.goldLight, minimumSize: const Size(64, 52), shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        foregroundColor: C.ink, minimumSize: const Size(64, 52), shape: shape, backgroundColor: C.card,
        side: const BorderSide(color: C.ink, width: 1.5), textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: C.ink, minimumSize: const Size(48, 48))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: C.card, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.line2)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.line2)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.gold, width: 2)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.card, indicatorColor: C.goldSoft, height: 66,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
    ),
    snackBarTheme: SnackBarThemeData(backgroundColor: C.ink, contentTextStyle: const TextStyle(color: C.goldLight, fontWeight: FontWeight.w500),
        behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    checkboxTheme: CheckboxThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.ink : null)),
    sliderTheme: const SliderThemeData(activeTrackColor: C.gold, thumbColor: C.gold, inactiveTrackColor: C.line2),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.goldLight : Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.ink : C.line2)),
  );
}
