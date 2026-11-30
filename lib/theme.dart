import 'package:flutter/material.dart';

/// ألوان البوستر: ورق قديم، نبيتي، ودهبي.
class C {
  static const wine = Color(0xFF7A1C2A);
  static const wineDark = Color(0xFF561320);
  static const gold = Color(0xFFC9A24A);
  static const goldSoft = Color(0xFFF3E3B5);
  static const paper = Color(0xFFF6EFE1);
  static const card = Color(0xFFFFFBF3);
  static const cream = Color(0xFFFBF3E2);
  static const ink = Color(0xFF2B1A14);
  static const muted = Color(0xFF8A7666);
  static const line = Color(0xFFE6D6B5);
  static const green = Color(0xFF2E7D32);
  static const red = Color(0xFFC62828);
  static const altar = Color(0xFFF0E1C8);
}

ThemeData appTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Cairo',
    colorScheme: ColorScheme.fromSeed(seedColor: C.wine, primary: C.wine, secondary: C.gold, surface: C.paper),
    scaffoldBackgroundColor: C.paper,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.wine,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 17, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.wine,
        side: const BorderSide(color: C.line, width: 1.4),
        backgroundColor: C.card,
        textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line, width: 1.4)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.gold, width: 2)),
    ),
    snackBarTheme: const SnackBarThemeData(backgroundColor: C.wineDark, contentTextStyle: TextStyle(fontFamily: 'Cairo', color: Colors.white)),
  );
}
