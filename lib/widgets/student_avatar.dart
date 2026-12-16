import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/app_theme.dart';
import '../utils/cloudinary_utils.dart';

class StudentAvatar extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final double radius;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? borderColor;
  final double borderWidth;
  final bool showInitialsFallback;
  final IconData fallbackIcon;

  const StudentAvatar({
    super.key,
    this.photoUrl,
    this.name = '',
    this.radius = 20,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.borderWidth = 0,
    this.showInitialsFallback = false,
    this.fallbackIcon = Icons.person_rounded,
  });

  bool get _hasValidPhoto =>
      photoUrl != null && photoUrl!.trim().isNotEmpty && photoUrl!.startsWith('http');

  @override
  Widget build(BuildContext context) {
    final effectiveBg = backgroundColor ?? AppTheme.primaryTint;
    final effectiveText = textColor ?? AppTheme.primary;
    final diameter = radius * 2;

    Widget fallbackContent;
    if (showInitialsFallback && name.trim().isNotEmpty) {
      final initial = name.trim().characters.first.toUpperCase();
      fallbackContent = Text(
        initial,
        style: GoogleFonts.outfit(
          fontSize: radius * 0.9,
          fontWeight: FontWeight.bold,
          color: effectiveText,
        ),
      );
    } else {
      fallbackContent = Icon(
        fallbackIcon,
        size: radius * 1.05,
        color: effectiveText,
      );
    }

    Widget avatarCore;
    if (_hasValidPhoto) {
      avatarCore = ClipOval(
        child: Image.network(
          optimizeCloudinaryUrl(
            photoUrl!.trim(),
            width: radius >= 75 ? 900 : 300,
          ),
          width: diameter,
          height: diameter,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              width: diameter,
              height: diameter,
              color: effectiveBg,
              child: Center(
                child: SizedBox(
                  width: radius * 0.7,
                  height: radius * 0.7,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(effectiveText),
                  ),
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            return Container(
              width: diameter,
              height: diameter,
              color: effectiveBg,
              alignment: Alignment.center,
              child: fallbackContent,
            );
          },
        ),
      );
    } else {
      avatarCore = Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: effectiveBg,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: fallbackContent,
      );
    }

    if (borderWidth > 0 && borderColor != null) {
      return Container(
        width: diameter + (borderWidth * 2),
        height: diameter + (borderWidth * 2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: borderColor!, width: borderWidth),
        ),
        child: avatarCore,
      );
    }

    return avatarCore;
  }
}
