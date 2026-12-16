import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';
import '../../providers/auth_provider.dart';
import '../../screens/admin/widgets/banner_management_dialog.dart';
import 'app_logo.dart';

class SidebarNavigation extends StatelessWidget {
  final String activeRoute;

  const SidebarNavigation({
    Key? key,
    required this.activeRoute,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final isAdmin = user?.isAdmin ?? false;
    final width = MediaQuery.of(context).size.width;
    final isTablet = ResponsiveUtils.isTablet(width);
    // On mobile this is inside a Drawer, so no width constraint needed there
    final sidebarWidth = isTablet ? 220.0 : 270.0;

    return SizedBox(
      width: ResponsiveUtils.isMobile(width) ? double.infinity : sidebarWidth,
      child: Container(
        height: double.infinity,
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(right: BorderSide(color: AppTheme.borderLight, width: 1)),
        ),
        child: Column(
          children: [
            // Brand header with logo & institution name
            Container(
              padding: EdgeInsets.symmetric(horizontal: isTablet ? 14 : 18, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppTheme.borderLight)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryTint,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                        ),
                        child: AppLogo(
                          height: isTablet ? 28 : 34,
                          variant: LogoVariant.iconOnly,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              'assets/images/masjid_arabic.png',
                              height: isTablet ? 14 : 17,
                              fit: BoxFit.contain,
                              errorBuilder: (c, e, s) => Text(
                                AppConstants.arabicName,
                                style: GoogleFonts.amiri(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Image.asset(
                              'assets/images/masjid_english.png',
                              height: isTablet ? 12 : 14,
                              fit: BoxFit.contain,
                              errorBuilder: (c, e, s) => Text(
                                AppConstants.englishName,
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryTint,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                        ),
                        child: Text(
                          isAdmin ? 'ADMIN CONSOLE' : 'TEACHER CONSOLE',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primary,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Menu items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: isAdmin
                    ? [
                        _buildSectionHeader('CORE'),
                        _buildMenuItem(context, title: 'Dashboard', icon: Icons.dashboard_rounded, route: AppRoutes.adminDashboard),
                        _buildMenuItem(context, title: 'Classes', icon: Icons.calendar_month_rounded, route: AppRoutes.adminClasses, badge: 'SCHEDULE'),
                        _buildMenuItem(context, title: 'Teachers', icon: Icons.person_search_rounded, route: AppRoutes.adminTeachers),
                        _buildMenuItem(context, title: 'Batches', icon: Icons.auto_awesome_motion_rounded, route: AppRoutes.adminBatches),
                        _buildMenuItem(context, title: 'Students', icon: Icons.people_alt_rounded, route: AppRoutes.adminStudents),
                        const SizedBox(height: 6),
                        _buildSectionHeader('ATTENDANCE & AUDIT'),
                        _buildMenuItem(context, title: 'Attendance', icon: Icons.fact_check_rounded, route: AppRoutes.adminAttendance),
                        _buildMenuItem(context, title: 'Daily Report', icon: Icons.assignment_turned_in_rounded, route: AppRoutes.adminDailyReport, badge: 'NEW'),
                        _buildMenuItem(context, title: 'Projects', icon: Icons.work_outline_rounded, route: AppRoutes.adminProjects, badge: 'NEW'),
                        _buildMenuItem(context, title: 'Student Marks', icon: Icons.grade_rounded, route: AppRoutes.adminMarks),
                        _buildMenuItem(context, title: 'Reports', icon: Icons.analytics_rounded, route: AppRoutes.adminReports),
                        _buildMenuItem(context, title: 'Events & Fest', icon: Icons.celebration_rounded, route: AppRoutes.adminEvents, badge: 'NEW'),
                        _buildMenuItem(
                          context,
                          title: 'Banner Media',
                          icon: Icons.video_collection_rounded,
                          route: '_banner_manager_',
                          badge: 'MEDIA',
                          onTap: () => BannerManagementDialog.show(context),
                        ),
                        _buildMenuItem(context, title: 'Achievements', icon: Icons.emoji_events_rounded, route: AppRoutes.adminAchievements, badge: 'NEW'),
                        _buildMenuItem(context, title: 'Settings', icon: Icons.settings_rounded, route: AppRoutes.adminSettings),
                      ]
                    : [
                        _buildSectionHeader('ACADEMIC'),
                        _buildMenuItem(context, title: 'Dashboard', icon: Icons.dashboard_rounded, route: AppRoutes.teacherDashboard),
                        _buildMenuItem(context, title: 'My Classes', icon: Icons.calendar_month_rounded, route: AppRoutes.teacherClasses),
                        _buildMenuItem(context, title: 'Daily Report', icon: Icons.assignment_turned_in_rounded, route: AppRoutes.teacherDailyReport),
                        _buildMenuItem(context, title: 'Projects', icon: Icons.work_outline_rounded, route: AppRoutes.teacherProjects, badge: 'NEW'),
                        _buildMenuItem(context, title: 'Student Marks', icon: Icons.grade_rounded, route: AppRoutes.teacherMarks),
                        _buildMenuItem(context, title: 'All Students', icon: Icons.people_alt_rounded, route: AppRoutes.teacherStudents),
                        _buildMenuItem(context, title: 'Batches', icon: Icons.auto_awesome_motion_rounded, route: AppRoutes.teacherBatches),
                      ],
              ),
            ),

            // Sign Out
            Padding(
              padding: const EdgeInsets.all(14),
              child: InkWell(
                onTap: () async {
                  // Close drawer first on mobile
                  if (Navigator.canPop(context)) Navigator.pop(context);
                  await authProvider.logout();
                  if (context.mounted) {
                    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (route) => false);
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                  decoration: BoxDecoration(
                    color: AppTheme.danger.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.danger.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.logout_rounded, color: AppTheme.danger, size: 20),
                      const SizedBox(width: 12),
                      Text('Sign Out', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.danger)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, top: 10, bottom: 4),
      child: Text(
        title,
        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.8),
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required String title,
    required IconData icon,
    required String route,
    String? badge,
    VoidCallback? onTap,
  }) {
    final isSelected = activeRoute == route;
    final isMobile = ResponsiveUtils.isMobile(MediaQuery.of(context).size.width);

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            // Close drawer on mobile
            if (isMobile && Navigator.canPop(context)) Navigator.pop(context);
            if (onTap != null) {
              onTap();
              return;
            }
            if (!isSelected) Navigator.pushReplacementNamed(context, route);
          },
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? AppTheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: isSelected
                  ? [BoxShadow(color: AppTheme.primary.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 3))]
                  : [],
            ),
            child: Row(
              children: [
                Icon(icon, color: isSelected ? Colors.white : AppTheme.textSecondary, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? Colors.white : AppTheme.textPrimary,
                    ),
                  ),
                ),
                if (badge != null && !isSelected)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      badge,
                      style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.primary),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
