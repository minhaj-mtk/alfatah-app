import 'package:flutter/material.dart';

/// Design tokens and styling helpers for Noorani Executive Teacher Dashboard.
class TeacherTheme {
  // Canvas & Background (Triple soft gradient from DESIGN.md)
  static const LinearGradient bgCanvasGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF8F6F0),
      Color(0xFFF3F5EF),
      Color(0xFFE7EEE6),
    ],
  );

  // Emerald Core (Hero & Primary)
  static const Color forestDeepGreen = Color(0xFF17381D);
  static const Color forestDark = Color(0xFF1D4225);
  static const Color forestMedium = Color(0xFF23502C);
  static const Color forestDeepest = Color(0xFF112F1C);
  static const Color forestBlack = Color(0xFF0F2413);

  // Accent Pill / Light Emerald
  static const Color accentPillBg = Color(0xFFE5EEE6);
  static const Color accentPillText = Color(0xFF23502C);
  static const Color emeraldLight = Color(0xFFD1FAE5);
  static const Color emeraldDarkText = Color(0xFF065F46);

  // Amber / Gold Accents
  static const Color activeGold = Color(0xFFCDA851);
  static const Color goldLight = Color(0xFFFDE68A);
  static const Color warningAmberBg = Color(0xFFFFF7ED);
  static const Color amberPillBg = Color(0xFFFEF3C7);
  static const Color amberPillBorder = Color(0xFFFDE68A);
  static const Color amberDarkText = Color(0xFF78350F);
  static const Color warningAmberText = Color(0xFF92400E);
  static const Color goldMuted = Color(0xFF9D7B32);

  // Status & Utility Colors
  static const Color emeraldBg = Color(0xFFECFDF5);
  static const Color emeraldBorder = Color(0xFFA7F3D0);
  static const Color emeraldText = Color(0xFF065F46);
  static const Color purpleBg = Color(0xFFF5F3FF);
  static const Color purpleText = Color(0xFF7C3AED);
  static const Color tealBg = Color(0xFFF0FDFA);
  static const Color tealText = Color(0xFF0D9488);
  static const Color blueBg = Color(0xFFEFF6FF);
  static const Color blueText = Color(0xFF0284C7);

  // Slate Text Colors
  static const Color textDarkSlate = Color(0xFF0F172A);
  static const Color textSlate800 = Color(0xFF1E293B);
  static const Color textSlate700 = Color(0xFF334155);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textLightMuted = Color(0xFF94A3B8);

  // Shadows
  static const BoxShadow glassShadow = BoxShadow(
    color: Color(0x0A112F1C),
    blurRadius: 20,
    offset: Offset(0, 6),
  );

  static const BoxShadow floatShadow = BoxShadow(
    color: Color(0x1F17381D),
    blurRadius: 34,
    offset: Offset(0, 14),
  );

  static const BoxShadow emeraldGlow = BoxShadow(
    color: Color(0x591D4225),
    blurRadius: 25,
    offset: Offset(0, 10),
  );

  // Glass Card Surface Decoration matching HTML Stitch spec
  static BoxDecoration glassCardDecoration({
    double borderRadius = 22,
    Color? surfaceColor,
    Border? border,
    List<BoxShadow>? shadows,
  }) {
    return BoxDecoration(
      color: surfaceColor ?? Colors.white.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(borderRadius),
      border: border ??
          Border.all(
            color: Colors.white.withValues(alpha: 0.95),
            width: 1.2,
          ),
      boxShadow: shadows ?? [glassShadow],
    );
  }
}
