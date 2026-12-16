import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';

enum LogoVariant {
  horizontal,
  stacked,
  iconOnly,
  nameOnly,
  arabicOnly,
  englishOnly,
  emblem,
}

class AppLogo extends StatelessWidget {
  final double? height;
  final double? width;
  final LogoVariant variant;
  final bool isDark;
  final VoidCallback? onTap;

  const AppLogo({
    Key? key,
    this.height = 42,
    this.width,
    this.variant = LogoVariant.horizontal,
    this.isDark = false,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Widget logoWidget;

    switch (variant) {
      case LogoVariant.iconOnly:
        final iconSize = height ?? 42;
        logoWidget = Image.asset(
          'assets/images/logo_icon.png',
          height: iconSize,
          width: width ?? iconSize,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => _buildFallbackIcon(iconSize),
        );
        break;

      case LogoVariant.horizontal:
        logoWidget = Image.asset(
          'assets/images/logo_horizontal.png',
          height: height,
          width: width,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => _buildFallbackHorizontal(height ?? 42),
        );
        break;

      case LogoVariant.stacked:
      case LogoVariant.emblem:
        logoWidget = Image.asset(
          'assets/images/masjid_emblem.png',
          height: height,
          width: width,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => _buildFallbackStacked(height ?? 64),
        );
        break;

      case LogoVariant.nameOnly:
        logoWidget = Image.asset(
          'assets/images/masjid_name.png',
          height: height,
          width: width,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => _buildFallbackName(height ?? 42),
        );
        break;

      case LogoVariant.arabicOnly:
        logoWidget = Image.asset(
          'assets/images/masjid_arabic.png',
          height: height,
          width: width,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => Text(
            AppConstants.arabicName,
            style: GoogleFonts.amiri(fontSize: (height ?? 30) * 0.7, color: AppTheme.primary, fontWeight: FontWeight.bold),
          ),
        );
        break;

      case LogoVariant.englishOnly:
        logoWidget = Image.asset(
          'assets/images/masjid_english.png',
          height: height,
          width: width,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => Text(
            AppConstants.englishName,
            style: GoogleFonts.outfit(fontSize: (height ?? 24) * 0.6, color: AppTheme.primary, fontWeight: FontWeight.bold, letterSpacing: 2),
          ),
        );
        break;
    }

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: logoWidget,
      );
    }

    return logoWidget;
  }

  Widget _buildFallbackIcon(double size) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.primary,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: Text(
          'F',
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: size * 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildFallbackHorizontal(double size) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildFallbackIcon(size),
        const SizedBox(width: 10),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppConstants.arabicName,
              style: GoogleFonts.amiri(
                color: AppTheme.primary,
                fontWeight: FontWeight.bold,
                fontSize: size * 0.38,
              ),
            ),
            Text(
              AppConstants.englishName,
              style: GoogleFonts.outfit(
                color: AppTheme.primary,
                fontWeight: FontWeight.bold,
                fontSize: size * 0.28,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFallbackStacked(double size) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildFallbackIcon(size * 0.5),
        const SizedBox(height: 6),
        Text(
          AppConstants.arabicName,
          style: GoogleFonts.amiri(
            color: AppTheme.primary,
            fontWeight: FontWeight.bold,
            fontSize: size * 0.25,
          ),
        ),
        Text(
          AppConstants.englishName,
          style: GoogleFonts.outfit(
            color: AppTheme.primary,
            fontWeight: FontWeight.bold,
            fontSize: size * 0.18,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackName(double size) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          AppConstants.arabicName,
          style: GoogleFonts.amiri(
            color: AppTheme.primary,
            fontWeight: FontWeight.bold,
            fontSize: size * 0.45,
          ),
        ),
        Text(
          AppConstants.englishName,
          style: GoogleFonts.outfit(
            color: AppTheme.primary,
            fontWeight: FontWeight.bold,
            fontSize: size * 0.3,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }
}
