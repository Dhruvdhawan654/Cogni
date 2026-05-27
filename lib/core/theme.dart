import 'package:flutter/material.dart';

/// CogniTrain theme – calm, accessible, elderly-friendly.
class AppTheme {
  AppTheme._();

  // ─── Brand Colours (calm palette) ───
  static const Color primarySeed = Color(0xFF5B7FD4);   // Soft blue
  static const Color secondary   = Color(0xFF7EC8A9);   // Mint green
  static const Color tertiary    = Color(0xFFF2C97D);   // Warm gold
  static const Color surface     = Color(0xFFF6F4F0);   // Warm white
  static const Color background  = Color(0xFFFDFCFA);   // Off-white
  static const Color error       = Color(0xFFD35D5D);   // Soft red
  static const Color onPrimary   = Colors.white;
  static const Color textPrimary = Color(0xFF2E2E2E);
  static const Color textSecondary = Color(0xFF6B6B6B);
  static const Color cardColor   = Colors.white;

  // ─── Difficulty Colours ───
  static const Color easy   = Color(0xFF7EC8A9);
  static const Color medium = Color(0xFFF2C97D);
  static const Color hard   = Color(0xFFD35D5D);

  // ─── Typography ───
  static const String _fontFamily = 'Roboto';

  static TextTheme get _textTheme => const TextTheme(
    displayLarge:  TextStyle(fontSize: 34, fontWeight: FontWeight.bold,   fontFamily: _fontFamily, color: textPrimary),
    displayMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.bold,   fontFamily: _fontFamily, color: textPrimary),
    headlineLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.w600,   fontFamily: _fontFamily, color: textPrimary),
    headlineMedium:TextStyle(fontSize: 22, fontWeight: FontWeight.w600,   fontFamily: _fontFamily, color: textPrimary),
    titleLarge:    TextStyle(fontSize: 20, fontWeight: FontWeight.w600,   fontFamily: _fontFamily, color: textPrimary),
    titleMedium:   TextStyle(fontSize: 18, fontWeight: FontWeight.w500,   fontFamily: _fontFamily, color: textPrimary),
    bodyLarge:     TextStyle(fontSize: 18, fontWeight: FontWeight.normal, fontFamily: _fontFamily, color: textPrimary),
    bodyMedium:    TextStyle(fontSize: 16, fontWeight: FontWeight.normal, fontFamily: _fontFamily, color: textSecondary),
    labelLarge:    TextStyle(fontSize: 18, fontWeight: FontWeight.w600,   fontFamily: _fontFamily, color: onPrimary),
  );

  // ─── Light Theme ───
  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primarySeed,
      secondary: secondary,
      tertiary: tertiary,
      surface: surface,
      error: error,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      textTheme: _textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.primary,
        foregroundColor: onPrimary,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: _textTheme.titleLarge?.copyWith(color: onPrimary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: onPrimary,
          minimumSize: const Size(double.infinity, 56),
          textStyle: _textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 2,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 2,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: cardColor,
        selectedItemColor: colorScheme.primary,
        unselectedItemColor: textSecondary,
        selectedLabelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 13),
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        hintStyle: _textTheme.bodyMedium,
      ),
    );
  }
}
