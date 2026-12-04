import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class Palette {
  static const ivory = Color(0xFFFAF8F4);
  static const emerald = Color(0xFF0F5132);
  static const sage = Color(0xFFE9F2EC);
  static const gold = Color(0xFFC59B27);
  static const ink = Color(0xFF181C19);
  static const muted = Color(0xFF737A75);
  static const line = Color(0xFFE9E6DF);
}

ThemeData buildTheme() {
  final text = GoogleFonts.plusJakartaSansTextTheme();
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: Palette.ivory,
    colorScheme: ColorScheme.fromSeed(seedColor: Palette.emerald, surface: Palette.ivory),
    textTheme: text.apply(bodyColor: Palette.ink, displayColor: Palette.ink),
    appBarTheme: const AppBarTheme(backgroundColor: Palette.ivory, foregroundColor: Palette.ink, elevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Palette.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Palette.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Palette.emerald, width: 1.5)),
    ),
  );
}
