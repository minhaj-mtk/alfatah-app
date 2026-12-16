import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Brand Palette - Masjid Al Fatah Olive Green & Clean White
  static const Color primary = Color(0xFF556C0A); // Masjid Al Fatah Brand Olive Green
  static const Color primaryDark = Color(0xFF3F5104);
  static const Color primaryLight = Color(0xFF6F8B10);
  static const Color primaryTint = Color(0xFFF5F8EC); // Light olive background tint
  static const Color primaryTintMedium = Color(0xFFEBF2D6);

  // Established Forest Green & Mint Theme Palette
  static const Color forestGreen = Color(0xFF1D4314);
  static const Color forestGreenDark = Color(0xFF122C0C);
  static const Color forestGreenLight = Color(0xFF2B5F1F);
  static const Color mintAccent = Color(0xFFE8F5E9);
  static const Color mintAccentLight = Color(0xFFF1F8F1);
  static const Color mintAccentDark = Color(0xFF81C784);
  static const Color softBg = Color(0xFFF8FAF7);
  static const Color goldAccent = Color(0xFFD4AF37);

  static const Color secondary = Color(0xFF0284C7); // Sky Blue Accent
  static const Color accent = Color(0xFF0D9488); // Jade / Teal Accent

  // White / Light Theme Surfaces
  static const Color bgLight = Color(0xFFF8FAFC); // Main light background
  static const Color surfaceLight = Color(0xFFFFFFFF); // Card & panel surface
  static const Color surfaceLightHover = Color(0xFFF1F5F9);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color dividerLight = Color(0xFFEEF2F6);

  // Modern Typography Colors
  static const Color textPrimary = Color(0xFF0F172A); // High contrast dark slate
  static const Color textSecondary = Color(0xFF475569); // Medium slate
  static const Color textMuted = Color(0xFF94A3B8); // Muted slate

  // Status & Utility Colors
  static const Color success = Color(0xFF10B981); // Emerald
  static const Color danger = Color(0xFFEF4444); // Crimson
  static const Color warning = Color(0xFFF59E0B); // Amber
  static const Color info = Color(0xFF0284C7); // Blue

  // Backward compatibility alias variables (mapped to light theme for clean uniform look)
  static const Color bgDark = bgLight;
  static const Color surfaceDark = surfaceLight;
  static const Color surfaceDarkHover = surfaceLightHover;
  static const Color borderDark = borderLight;
  static const Color dividerDark = dividerLight;

  // Active Light Theme
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      dividerColor: Colors.transparent,
      colorScheme: const ColorScheme.light(
        primary: primary,
        secondary: secondary,
        surface: surfaceLight,
        background: bgLight,
        error: danger,
        onPrimary: Colors.white,
        onSurface: textPrimary,
      ),
      textTheme: TextTheme(
        displayLarge: GoogleFonts.outfit(fontSize: 32, fontWeight: FontWeight.bold, color: textPrimary),
        displayMedium: GoogleFonts.outfit(fontSize: 26, fontWeight: FontWeight.bold, color: textPrimary),
        titleLarge: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.w600, color: textPrimary),
        titleMedium: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: textPrimary),
        bodyLarge: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.normal, color: textPrimary),
        bodyMedium: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.normal, color: textSecondary),
        labelLarge: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
      ),
      cardTheme: CardThemeData(
        color: surfaceLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderLight, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: GoogleFonts.inter(color: textMuted, fontSize: 14),
        labelStyle: GoogleFonts.inter(color: textSecondary, fontSize: 14, fontWeight: FontWeight.w500),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: danger),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 1,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: borderLight),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingTextStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: textSecondary),
        dataTextStyle: GoogleFonts.inter(fontSize: 14, color: textPrimary),
        dividerThickness: 0,
      ),
    );
  }

  // Dark Theme (kept for fallback)
  static ThemeData get darkTheme => lightTheme;
}
