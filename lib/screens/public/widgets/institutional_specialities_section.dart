import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/app_theme.dart';

class _SpecialityItem {
  final String number;
  final String badge;
  final String title;
  final IconData icon;

  const _SpecialityItem({
    required this.number,
    required this.badge,
    required this.title,
    required this.icon,
  });
}

const List<_SpecialityItem> _institutionalSpecialities = [
  _SpecialityItem(
    number: '01',
    badge: 'Classical Dars',
    title: 'Traditional Dars education up to Mukhtasar',
    icon: Icons.mosque_rounded,
  ),
  _SpecialityItem(
    number: '02',
    badge: '5 Languages',
    title: 'Foreign language training in Spanish, German, French, Arabic and English',
    icon: Icons.translate_rounded,
  ),
  _SpecialityItem(
    number: '03',
    badge: 'Competitive Exams',
    title: 'Special coaching for UPSC, PSC and NET/JRF examinations',
    icon: Icons.workspace_premium_rounded,
  ),
  _SpecialityItem(
    number: '04',
    badge: 'Global Pathways',
    title: 'Special guidance for higher studies at international universities',
    icon: Icons.public_rounded,
  ),
  _SpecialityItem(
    number: '05',
    badge: 'Research & Study',
    title: 'Well-equipped Research Centre & Library',
    icon: Icons.local_library_rounded,
  ),
  _SpecialityItem(
    number: '06',
    badge: 'Holistic Growth',
    title: 'Personal Development Courses',
    icon: Icons.trending_up_rounded,
  ),
];

/// Displays the institution's 6 core specialities and key highlights cleanly
/// across both mobile About Us views and desktop landing showcase sections.
class InstitutionalSpecialitiesSection extends StatelessWidget {
  final bool centeredHeader;
  final bool compact;

  const InstitutionalSpecialitiesSection({
    super.key,
    this.centeredHeader = false,
    this.compact = false,
  });

  static const Color _deepEmerald = Color(0xFF1B4332);
  static const Color _sageBorder = Color(0xFFE2E8F0);
  static const Color _mintSurface = Color(0xFFE8F5E9);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          centeredHeader ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        // Accent pill badge
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 14,
            vertical: compact ? 4 : 6,
          ),
          decoration: BoxDecoration(
            color: _mintSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _deepEmerald.withValues(alpha: 0.22),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: compact ? 13 : 15,
                color: _deepEmerald,
              ),
              const SizedBox(width: 6),
              Text(
                'OUR SPECIALITIES & KEY HIGHLIGHTS',
                style: GoogleFonts.inter(
                  fontSize: compact ? 9.5 : 11,
                  fontWeight: FontWeight.bold,
                  color: _deepEmerald,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 12),

        Text(
          'Institutional Specialities',
          textAlign: centeredHeader ? TextAlign.center : TextAlign.start,
          style: GoogleFonts.outfit(
            fontSize: compact ? 18 : 26,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        SizedBox(height: compact ? 4 : 6),

        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: centeredHeader ? 680 : double.infinity),
          child: Text(
            'Integrating classical Islamic scholarship with global languages, competitive exam preparation, research excellence, and personal growth.',
            textAlign: centeredHeader ? TextAlign.center : TextAlign.start,
            style: GoogleFonts.inter(
              fontSize: compact ? 12 : 13.5,
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
          ),
        ),
        SizedBox(height: compact ? 12 : 24),

        LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final int columns;
            if (maxWidth >= 880) {
              columns = 3;
            } else if (maxWidth >= 540) {
              columns = 2;
            } else {
              columns = 1;
            }

            final spacing = compact ? 10.0 : 14.0;
            if (columns == 1) {
              return Column(
                children: [
                  for (var i = 0; i < _institutionalSpecialities.length; i++) ...[
                    _SpecialityCard(
                      item: _institutionalSpecialities[i],
                      compact: compact,
                    ),
                    if (i < _institutionalSpecialities.length - 1)
                      SizedBox(height: spacing),
                  ],
                ],
              );
            }

            final rows = <Widget>[];
            for (var i = 0; i < _institutionalSpecialities.length; i += columns) {
              final rowItems = _institutionalSpecialities.sublist(
                i,
                (i + columns).clamp(0, _institutionalSpecialities.length),
              );
              rows.add(
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = 0; j < columns; j++) ...[
                        Expanded(
                          child: j < rowItems.length
                              ? _SpecialityCard(
                                  item: rowItems[j],
                                  compact: compact,
                                )
                              : const SizedBox.shrink(),
                        ),
                        if (j < columns - 1) SizedBox(width: spacing),
                      ],
                    ],
                  ),
                ),
              );
              if (i + columns < _institutionalSpecialities.length) {
                rows.add(SizedBox(height: spacing));
              }
            }

            return Column(children: rows);
          },
        ),
      ],
    );
  }
}

class _SpecialityCard extends StatelessWidget {
  final _SpecialityItem item;
  final bool compact;

  const _SpecialityCard({
    required this.item,
    required this.compact,
  });

  static const Color _deepEmerald = InstitutionalSpecialitiesSection._deepEmerald;
  static const Color _sageBorder = InstitutionalSpecialitiesSection._sageBorder;
  static const Color _mintSurface = InstitutionalSpecialitiesSection._mintSurface;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 13 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _sageBorder, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: _deepEmerald.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: compact ? 40 : 44,
            height: compact ? 40 : 44,
            decoration: BoxDecoration(
              color: _mintSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _deepEmerald.withValues(alpha: 0.18),
              ),
            ),
            alignment: Alignment.center,
            child: Icon(
              item.icon,
              size: compact ? 20 : 22,
              color: _deepEmerald,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _deepEmerald.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _deepEmerald.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Text(
                        item.number,
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: _deepEmerald,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _mintSurface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.badge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _deepEmerald,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  style: GoogleFonts.outfit(
                    fontSize: compact ? 13.5 : 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
