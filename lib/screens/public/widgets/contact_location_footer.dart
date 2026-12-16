import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../../../core/route_guard.dart';
import '../../../core/responsive_utils.dart';
import '../../../widgets/app_logo.dart';
import '../utils/public_link_utils.dart';
import 'official_social_links.dart';

class ContactLocationFooter extends StatelessWidget {
  final VoidCallback? onBackToTop;

  const ContactLocationFooter({
    super.key,
    this.onBackToTop,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(width);
    final isSmall = ResponsiveUtils.isSmallMobile(width);

    return Container(
      width: double.infinity,
      color: const Color(0xFF0D1E0A), // Deepest forest green
      child: Column(
        children: [
          // ==================== MAIN CONTACT & LOCATION CONTAINER ====================
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isSmall ? 16 : (isMobile ? 24 : 48),
              vertical: isSmall ? 40 : 64,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Section Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.contact_support_rounded,
                            size: 15,
                            color: Color(0xFFC8E6C9),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'GET IN TOUCH & VISIT US',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFC8E6C9),
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    Text(
                      'Contact & Campus Location',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        fontSize: isSmall ? 26 : (isMobile ? 30 : 36),
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      'التواصل وموقع المسجد والأكاديمية',
                      style: GoogleFonts.amiri(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFD4EAD4),
                      ),
                    ),

                    const SizedBox(height: 12),

                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Text(
                        'We welcome prospective students, guardians, scholars, and community members. Reach out to our administrative desk or locate our mosque on Google Maps.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: Colors.white.withValues(alpha: 0.8),
                          height: 1.5,
                        ),
                      ),
                    ),

                    const SizedBox(height: 40),

                    // ==================== 3 CONTACT CARDS ====================
                    _buildContactCardsGrid(context, isMobile),

                    const SizedBox(height: 48),

                    // ==================== MAPS HERO PREVIEW CARD ====================
                    _buildMapsPreviewCard(context, isMobile),

                    const SizedBox(height: 36),

                    // ==================== OFFICIAL SOCIAL PAGES ====================
                    const OfficialSocialCardsSection(
                      isDark: true,
                      sideBySideBreakpoint: 600,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ==================== LOWER FOOTER / COPYRIGHT BAR ====================
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: isSmall ? 16 : 32,
              vertical: 24,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Left Brand
                        Expanded(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const AppLogo(
                                  height: 26,
                                  width: 26,
                                  variant: LogoVariant.iconOnly,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppConstants.arabicName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.amiri(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      AppConstants.englishName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white70,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(width: 12),

                        // Social Links + Portal Login Shortcut
                        Flexible(
                          flex: isMobile ? 0 : 1,
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              if (!isMobile)
                                const OfficialSocialPillBar(
                                  isDark: true,
                                  compact: true,
                                ),
                              ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.pushNamed(context, AppRoutes.login);
                                },
                                icon: const Icon(Icons.login_rounded, size: 14),
                                label: Text(
                                  'Portal Login',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.forestGreen,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    if (isMobile) ...[
                      const SizedBox(height: 14),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: OfficialSocialPillBar(
                          isDark: true,
                          compact: true,
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),
                    const Divider(color: Colors.white12, height: 1),
                    const SizedBox(height: 18),

                    // Copyright & Islamic Blessing
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 10,
                      children: [
                        Text(
                          '© 2026 ${AppConstants.appFullName}. All rights reserved.',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: Colors.white60,
                          ),
                        ),
                        Text(
                          'بارك الله فيكم • Pulamanthole, Malappuram',
                          style: GoogleFonts.amiri(
                            fontSize: 14,
                            color: const Color(0xFFC8E6C9),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactCardsGrid(BuildContext context, bool isMobile) {
    final cards = [
      _ContactInfoCard(
        icon: Icons.phone_in_talk_rounded,
        title: 'Click-to-Call & Phone',
        value: AppConstants.contactPhone,
        subtitle: 'Administrative Desk (9 AM - 6 PM)',
        actionLabel: 'Call Now',
        actionIcon: Icons.call_rounded,
        onAction: () => PublicLinkUtils.callPhone(context),
        secondaryActionLabel: 'WhatsApp',
        onSecondaryAction: () => PublicLinkUtils.openWhatsApp(context),
      ),
      _ContactInfoCard(
        icon: Icons.email_rounded,
        title: 'Click-to-Email',
        value: AppConstants.contactEmail,
        subtitle: 'Admissions & Inquiries',
        actionLabel: 'Send Email',
        actionIcon: Icons.send_rounded,
        onAction: () => PublicLinkUtils.sendEmail(context),
      ),
      _ContactInfoCard(
        icon: Icons.location_pin,
        title: 'Campus & Mosque',
        value: AppConstants.campusLocation,
        subtitle: 'Pulamanthole, Malappuram, Kerala',
        actionLabel: 'Locate on Google Maps',
        actionIcon: Icons.map_rounded,
        onAction: () => PublicLinkUtils.openMap(context),
      ),
    ];

    if (isMobile) {
      return Column(
        children: cards
            .map((c) => Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: c,
                ))
            .toList(),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: cards
          .map((c) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: c,
                ),
              ))
          .toList(),
    );
  }

  Widget _buildMapsPreviewCard(BuildContext context, bool isMobile) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
          width: 1.2,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // Background Image
            Opacity(
              opacity: 0.35,
              child: Image.asset(
                'assets/images/download (8).jpg',
                height: isMobile ? 250 : 185,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 180,
                  color: AppTheme.forestGreen,
                ),
              ),
            ),

            // Content Overlay
            Padding(
              padding: const EdgeInsets.all(24),
              child: isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildMapsContent(),
                        const SizedBox(height: 18),
                        _buildMapsButton(context),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: _buildMapsContent()),
                        const SizedBox(width: 24),
                        _buildMapsButton(context),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapsContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFC8E6C9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.directions_rounded,
                color: AppTheme.forestGreen,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Visit Masjid Al Fatah Campus',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Located strategically in Pulamanthole, Malappuram district. Easily accessible with public transit and private transport.',
          style: GoogleFonts.inter(
            fontSize: 13,
            color: Colors.white.withValues(alpha: 0.85),
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildMapsButton(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => PublicLinkUtils.openMap(context),
      icon: const Icon(Icons.open_in_new_rounded, size: 16),
      label: Text(
        'Locate on Google Maps',
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.3,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.forestGreen,
        elevation: 2,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}

class _ContactInfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final String subtitle;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  const _ContactInfoCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: const Color(0xFFC8E6C9), size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          SelectableText(
            value,
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            subtitle,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              color: Colors.white60,
            ),
          ),

          const SizedBox(height: 20),

          // Primary Action Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onAction,
              icon: Icon(actionIcon, size: 15),
              label: Text(
                actionLabel,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppTheme.forestGreen,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),

          // Optional Secondary Action Button (e.g. WhatsApp)
          if (secondaryActionLabel != null && onSecondaryAction != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onSecondaryAction,
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15, color: Color(0xFF25D366)),
                label: Text(
                  secondaryActionLabel!,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF25D366)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
