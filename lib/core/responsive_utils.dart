import 'dart:math';
import 'package:flutter/material.dart';

/// Responsive breakpoints and helpers for Al Fatah Integrated Dars app.
class ResponsiveUtils {
  /// Mobile: < 600px
  static const double mobileBreak = 600;

  /// Tablet: 600-1024px
  static const double tabletBreak = 1024;

  /// Small Mobile (e.g. iPhone SE, narrow phones): < 380px
  static const double smallMobileBreak = 380;

  static bool isSmallMobile(double width) => width < smallMobileBreak;
  static bool isMobile(double width) => width < mobileBreak;
  static bool isNarrow(double width) => width < 700;
  static bool isTablet(double width) => width >= mobileBreak && width < tabletBreak;
  static bool isDesktop(double width) => width >= tabletBreak;

  /// Sidebar permanently visible only on desktop (>= 1024px)
  static bool showSidebar(double width) => width >= tabletBreak;

  /// Content padding: tighter on mobile and narrow screens
  static double pagePadding(double width) {
    if (isSmallMobile(width)) return 12;
    if (isMobile(width)) return 16;
    return 24;
  }

  /// Card border radius
  static double cardRadius(double width) => isMobile(width) ? 14 : 16;

  /// Responsive dialog width constraint to prevent overflow on mobile
  static double dialogWidth(BuildContext context, {double maxWidth = 500}) {
    final screenWidth = MediaQuery.of(context).size.width;
    return min(maxWidth, screenWidth * 0.92);
  }

  /// Adaptive grid column count
  static int gridColumns(double width, {int mobile = 1, int tablet = 2, int desktop = 4}) {
    if (width < mobileBreak) return mobile;
    if (width < tabletBreak) return tablet;
    return desktop;
  }

  /// Adaptive aspect ratio for 2-column stat cards to prevent bottom RenderFlex overflow
  static double statCardAspectRatio(double width) {
    if (width < 360) return 1.12;
    if (width < 400) return 1.20;
    if (width < 600) return 1.28;
    return 1.35;
  }
}
