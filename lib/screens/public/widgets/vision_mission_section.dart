import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../../../core/responsive_utils.dart';
import 'institutional_specialities_section.dart';

class VisionMissionSection extends StatelessWidget {
  const VisionMissionSection({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(width);
    final isSmall = ResponsiveUtils.isSmallMobile(width);

    return Container(
      width: double.infinity,
      color: AppTheme.softBg,
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? 16 : (isMobile ? 20 : 40),
        vertical: isSmall ? 40 : 64,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ==================== SECTION PILL & HEADING ====================
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.mintAccent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppTheme.forestGreen.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      size: 15,
                      color: AppTheme.forestGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'OUR FOUNDATION & PURPOSE',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.forestGreen,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Vision & Mission',
                style: GoogleFonts.outfit(
                  fontSize: isSmall ? 26 : (isMobile ? 30 : 36),
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'رؤيتنا ورسالتنا التربوية',
                style: GoogleFonts.amiri(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.forestGreen,
                ),
              ),

              const SizedBox(height: 12),

              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Text(
                  'Bridging classical Islamic erudition with 21st-century academic rigor to develop visionary scholars, thinkers, and ethical leaders.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppTheme.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),

              const SizedBox(height: 40),

              // ==================== VISION & MISSION CARDS ====================
              if (isMobile)
                Column(
                  children: [
                    _buildVisionCard(context),
                    const SizedBox(height: 24),
                    _buildMissionCard(context),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildVisionCard(context)),
                    const SizedBox(width: 28),
                    Expanded(child: _buildMissionCard(context)),
                  ],
                ),

              const SizedBox(height: 48),

              const InstitutionalSpecialitiesSection(
                centeredHeader: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVisionCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.forestGreen.withValues(alpha: 0.18),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.forestGreen.withValues(alpha: 0.05),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Subtle top corner badge accent
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: const BoxDecoration(
                color: AppTheme.forestGreen,
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(16),
                ),
              ),
              child: Text(
                'VISION',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon Header
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.mintAccent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.forestGreen.withValues(alpha: 0.2),
                    ),
                  ),
                  child: const Icon(
                    Icons.visibility_rounded,
                    size: 32,
                    color: AppTheme.forestGreen,
                  ),
                ),

                const SizedBox(height: 20),

                // Title
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      'Our Vision',
                      style: GoogleFonts.outfit(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'الرؤية',
                      style: GoogleFonts.amiri(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.forestGreen,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Vision Text
                Text(
                  AppConstants.vision,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppTheme.textSecondary,
                    height: 1.65,
                    fontWeight: FontWeight.w400,
                  ),
                ),

                const SizedBox(height: 24),

                // Vision Tags / Badges
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FeaturePill(label: 'Global Competence', icon: Icons.public_rounded),
                    _FeaturePill(label: 'Firm Spiritual Roots', icon: Icons.spa_rounded),
                    _FeaturePill(label: 'Moral Integrity', icon: Icons.verified_user_rounded),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMissionCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.forestGreen.withValues(alpha: 0.18),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.forestGreen.withValues(alpha: 0.05),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Subtle top corner badge accent
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: const BoxDecoration(
                color: AppTheme.forestGreen,
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(16),
                ),
              ),
              child: Text(
                'MISSION',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon Header
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.mintAccent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.forestGreen.withValues(alpha: 0.2),
                    ),
                  ),
                  child: const Icon(
                    Icons.track_changes_rounded,
                    size: 32,
                    color: AppTheme.forestGreen,
                  ),
                ),

                const SizedBox(height: 20),

                // Title
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      'Our Mission',
                      style: GoogleFonts.outfit(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'الرسالة',
                      style: GoogleFonts.amiri(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.forestGreen,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Mission Text
                Text(
                  AppConstants.mission,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppTheme.textSecondary,
                    height: 1.65,
                    fontWeight: FontWeight.w400,
                  ),
                ),

                const SizedBox(height: 24),

                // Mission Tags / Badges
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FeaturePill(label: 'Traditional Scholarship', icon: Icons.menu_book_rounded),
                    _FeaturePill(label: 'Modern Education', icon: Icons.laptop_chromebook_rounded),
                    _FeaturePill(label: 'Continuous Mentorship', icon: Icons.psychology_alt_rounded),
                    _FeaturePill(label: 'Future-Ready Ecosystem', icon: Icons.rocket_launch_rounded),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  final String label;
  final IconData icon;

  const _FeaturePill({
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.mintAccent.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppTheme.forestGreen.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.forestGreen),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.forestGreen,
            ),
          ),
        ],
      ),
    );
  }
}
