import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// A reusable top AppBar Header Logo widget representing the Al Fatah Dars branding.
///
/// Layout specifications:
/// - Logo Container: 44x44 rounded box with light mint-green background (`0xFFE8F5E9`),
///   subtle border (`0xFFC8E6C9`), and institution emblem (`0xFF2E5A1C`).
/// - Gap: 12px horizontal spacing.
/// - Title Row: 'Al Fatah Dars' in bold dark navy/black (`0xFF0F1E2A`) paired with
///   a 'DARS' badge pill (`0xFFE8F0E8` bg, `0xFF2E5A1C` text).
/// - Location Row: Location pin icon (`0xFF1D4314`), campus name ('Pulamanthole, Malappuram'),
///   and dropdown arrow (`0xFF718096`).
class AlFatahHeaderLogoWidget extends StatelessWidget {
  /// Main title text (defaults to 'Al Fatah Dars').
  final String title;

  /// Category pill badge text (defaults to 'DARS').
  final String badgeText;

  /// Location subtitle text (defaults to 'Pulamanthole, Malappuram').
  final String locationText;

  /// Path to the logo image asset.
  final String logoAsset;

  /// Optional color tint for the emblem icon/logo.
  final Color? logoColor;

  /// Width & height of the logo container (defaults to 44).
  final double logoSize;

  /// Optional callback when the entire logo or header is tapped.
  final VoidCallback? onTap;

  /// Whether to display the category pill badge.
  final bool showBadge;

  /// Whether to display the location subtitle row.
  final bool showLocation;

  const AlFatahHeaderLogoWidget({
    super.key,
    this.title = 'Al Fatah Dars',
    this.badgeText = 'DARS',
    this.locationText = 'Pulamanthole, Malappuram',
    this.logoAsset = 'assets/images/logo_icon.png',
    this.logoColor = const Color(0xFF2E5A1C),
    this.logoSize = 44.0,
    this.onTap,
    this.showBadge = true,
    this.showLocation = true,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.of(context).size.width < 400;

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 1. Logo Container (Left)
        _buildLogoContainer(),

        // Horizontal gap
        SizedBox(width: isCompact ? 8 : 12),

        // 2. Text & Badges (Right)
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildTitleRow(isCompact: isCompact),
              if (showLocation) ...[
                const SizedBox(height: 2),
                _buildLocationRow(context, isCompact: isCompact),
              ],
            ],
          ),
        ),
      ],
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: content,
      );
    }

    return content;
  }

  /// Builds the 44x44 rounded square logo box.
  Widget _buildLogoContainer() {
    return Container(
      width: logoSize,
      height: logoSize,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFC8E6C9),
          width: 1.0,
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(5.0),
          child: Image.asset(
            logoAsset,
            fit: BoxFit.contain,
            color: logoColor,
            errorBuilder: (context, error, stackTrace) => Icon(
              Icons.mosque_rounded,
              color: logoColor ?? const Color(0xFF2E5A1C),
              size: logoSize * 0.55,
            ),
          ),
        ),
      ),
    );
  }

  /// Builds the top row with Title and Pill Badge.
  Widget _buildTitleRow({bool isCompact = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: isCompact ? 15 : 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F1E2A),
              letterSpacing: -0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (showBadge && badgeText.isNotEmpty) ...[
          SizedBox(width: isCompact ? 5 : 8),
          Container(
            padding: EdgeInsets.symmetric(horizontal: isCompact ? 6 : 8, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F0E8),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badgeText.toUpperCase(),
              style: GoogleFonts.inter(
                fontSize: isCompact ? 9 : 11,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF2E5A1C),
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Builds the second line containing the static location pin and location text.
  Widget _buildLocationRow(BuildContext context, {bool isCompact = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.location_on,
          size: isCompact ? 12 : 14,
          color: const Color(0xFF1D4314),
        ),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            locationText,
            style: GoogleFonts.inter(
              fontSize: isCompact ? 11 : 13,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF4A5568),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
