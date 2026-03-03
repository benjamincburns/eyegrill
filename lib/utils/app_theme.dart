import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Dark Theme Colors
  static const Color _darkBackground = Color(0xFF0F172A); // slate-900
  static const Color _darkCardBg = Color(0xFF1E293B); // slate-800
  static const Color _darkText = Color(0xFFF8FAFC); // slate-50

  // Light Theme Colors
  static const Color _lightBackground = Color(0xFFF1F5F9); // slate-100
  static const Color _lightCardBg = Color(0xFFFFFFFF); // white
  static const Color _lightText = Color(0xFF0F172A); // slate-900

  // Shared Accents
  static const Color accentCrimson = Color(0xFFEF4444); // red-500
  static const Color accentOrange = Color(0xFFF97316); // orange-500
  static const Color accentBlue = Color(0xFF3B82F6); // blue-500
  static const Color accentGreen = Color(0xFF10B981); // emerald-500

  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      primaryColor: accentOrange,
      scaffoldBackgroundColor: _lightBackground,
      colorScheme: const ColorScheme.light(
        primary: accentOrange,
        secondary: accentBlue,
        error: accentCrimson,
        surface: _lightCardBg,
        onSurface: _lightText,
      ),
      textTheme: GoogleFonts.outfitTextTheme().apply(
        bodyColor: _lightText,
        displayColor: _lightText,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _lightText),
        titleTextStyle: TextStyle(
          color: _lightText,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: _lightCardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 0,
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: accentOrange,
      scaffoldBackgroundColor: _darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: accentOrange,
        secondary: accentBlue,
        error: accentCrimson,
        surface: _darkCardBg,
        onSurface: _darkText,
      ),
      textTheme: GoogleFonts.outfitTextTheme().apply(
        bodyColor: _darkText,
        displayColor: _darkText,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _darkText),
        titleTextStyle: TextStyle(
          color: _darkText,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: _darkCardBg.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
        elevation: 0,
      ),
    );
  }
}
