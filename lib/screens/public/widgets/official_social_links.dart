import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../utils/public_link_utils.dart';

enum OfficialSocialPlatform { instagram, facebook }

class _SocialPlatformSpec {
  final OfficialSocialPlatform platform;
  final String name;
  final String handle;
  final String actionLabel;
  final List<Color> gradientColors;
  final Color accentColor;
  final Future<void> Function(BuildContext context) onTap;

  const _SocialPlatformSpec({
    required this.platform,
    required this.name,
    required this.handle,
    required this.actionLabel,
    required this.gradientColors,
    required this.accentColor,
    required this.onTap,
  });
}

const List<_SocialPlatformSpec> _officialSocialPlatforms = [
  _SocialPlatformSpec(
    platform: OfficialSocialPlatform.instagram,
    name: 'Instagram',
    handle: AppConstants.instagramHandle,
    actionLabel: 'Follow',
    gradientColors: [
      Color(0xFFF58529),
      Color(0xFFDD2A7B),
      Color(0xFF8134AF),
      Color(0xFF515BD4),
    ],
    accentColor: Color(0xFFDD2A7B),
    onTap: PublicLinkUtils.openInstagram,
  ),
  _SocialPlatformSpec(
    platform: OfficialSocialPlatform.facebook,
    name: 'Facebook',
    handle: AppConstants.facebookPageName,
    actionLabel: 'Follow',
    gradientColors: [
      Color(0xFF1877F2),
      Color(0xFF0E5FD8),
    ],
    accentColor: Color(0xFF1877F2),
    onTap: PublicLinkUtils.openFacebook,
  ),
];

/// Crisp vector social media glyph for Instagram and Facebook without external icon packages.
class OfficialSocialIcon extends StatelessWidget {
  final OfficialSocialPlatform platform;
  final double size;
  final Color color;

  const OfficialSocialIcon({
    super.key,
    required this.platform,
    this.size = 20,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: platform == OfficialSocialPlatform.instagram
          ? _InstagramGlyphPainter(color: color)
          : _FacebookGlyphPainter(color: color),
    );
  }
}

class _InstagramGlyphPainter extends CustomPainter {
  final Color color;

  const _InstagramGlyphPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final outerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.14, s * 0.14, s * 0.72, s * 0.72),
      Radius.circular(s * 0.22),
    );
    canvas.drawRRect(outerRect, stroke);
    canvas.drawCircle(Offset(s * 0.5, s * 0.5), s * 0.175, stroke);

    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(s * 0.70, s * 0.30), s * 0.055, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _InstagramGlyphPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FacebookGlyphPainter extends CustomPainter {
  final Color color;

  const _FacebookGlyphPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(s * 0.56, s * 0.88)
      ..lineTo(s * 0.56, s * 0.53)
      ..lineTo(s * 0.68, s * 0.53)
      ..lineTo(s * 0.70, s * 0.40)
      ..lineTo(s * 0.56, s * 0.40)
      ..lineTo(s * 0.56, s * 0.32)
      ..quadraticBezierTo(s * 0.56, s * 0.25, s * 0.63, s * 0.25)
      ..lineTo(s * 0.71, s * 0.25)
      ..lineTo(s * 0.71, s * 0.13)
      ..lineTo(s * 0.59, s * 0.13)
      ..quadraticBezierTo(s * 0.42, s * 0.13, s * 0.42, s * 0.30)
      ..lineTo(s * 0.42, s * 0.40)
      ..lineTo(s * 0.31, s * 0.40)
      ..lineTo(s * 0.31, s * 0.53)
      ..lineTo(s * 0.42, s * 0.53)
      ..lineTo(s * 0.42, s * 0.88)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _FacebookGlyphPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// "Follow Our Official Pages" section with styled, tappable Instagram and Facebook cards.
class OfficialSocialCardsSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool isDark;
  final double sideBySideBreakpoint;

  const OfficialSocialCardsSection({
    super.key,
    this.title = 'Follow Our Official Pages',
    this.subtitle = 'Al Fatah Integrated Dars • Masjidul Fatah, Pulamanthole',
    this.isDark = false,
    this.sideBySideBreakpoint = 520,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor = isDark ? Colors.white : AppTheme.textPrimary;
    final subtitleColor =
        isDark ? Colors.white.withValues(alpha: 0.75) : AppTheme.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: isDark ? 19 : 17,
            fontWeight: FontWeight.bold,
            color: titleColor,
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: subtitleColor,
            ),
          ),
        ],
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final useRow = constraints.maxWidth >= sideBySideBreakpoint;
            if (useRow) {
              return Row(
                children: [
                  Expanded(
                    child: _OfficialSocialCard(
                      spec: _officialSocialPlatforms[0],
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _OfficialSocialCard(
                      spec: _officialSocialPlatforms[1],
                      isDark: isDark,
                    ),
                  ),
                ],
              );
            }
            return Column(
              children: [
                _OfficialSocialCard(
                  spec: _officialSocialPlatforms[0],
                  isDark: isDark,
                ),
                const SizedBox(height: 10),
                _OfficialSocialCard(
                  spec: _officialSocialPlatforms[1],
                  isDark: isDark,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _OfficialSocialCard extends StatelessWidget {
  final _SocialPlatformSpec spec;
  final bool isDark;

  const _OfficialSocialCard({
    required this.spec,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor =
        isDark ? Colors.white.withValues(alpha: 0.08) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : AppTheme.borderLight;
    final titleColor = isDark ? Colors.white : AppTheme.textPrimary;
    final handleColor = isDark
        ? Colors.white.withValues(alpha: 0.78)
        : AppTheme.textSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => spec.onTap(context),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: isDark ? 1.2 : 1.0),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: spec.gradientColors,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: spec.accentColor.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: OfficialSocialIcon(
                  platform: spec.platform,
                  size: 22,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spec.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      spec.handle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: handleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : spec.accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.22)
                        : spec.accentColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      spec.actionLabel,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : spec.accentColor,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.open_in_new_rounded,
                      size: 13,
                      color: isDark ? Colors.white : spec.accentColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact pill/icon buttons for Instagram & Facebook in footers and quick action bars.
class OfficialSocialPillBar extends StatelessWidget {
  final bool isDark;
  final bool showHandle;
  final bool compact;
  final WrapAlignment alignment;

  const OfficialSocialPillBar({
    super.key,
    this.isDark = true,
    this.showHandle = false,
    this.compact = false,
    this.alignment = WrapAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: alignment,
      spacing: compact ? 8 : 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: _officialSocialPlatforms.map((spec) {
        final labelText = showHandle ? '${spec.name} • ${spec.handle}' : spec.name;
        final bgColor = isDark
            ? Colors.white.withValues(alpha: 0.10)
            : const Color(0xFFF8FAF7);
        final borderColor = isDark
            ? Colors.white.withValues(alpha: 0.20)
            : AppTheme.borderLight;
        final textColor = isDark ? Colors.white : AppTheme.textPrimary;

        return Tooltip(
          message: '${spec.name}: ${spec.handle}',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => spec.onTap(context),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 10 : 12,
                  vertical: compact ? 6 : 8,
                ),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: compact ? 20 : 24,
                      height: compact ? 20 : 24,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                          colors: spec.gradientColors,
                        ),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      alignment: Alignment.center,
                      child: OfficialSocialIcon(
                        platform: spec.platform,
                        size: compact ? 13 : 15,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      labelText,
                      style: GoogleFonts.inter(
                        fontSize: compact ? 11.5 : 12,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
