import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart';
import '../../core/responsive_utils.dart';
import '../../core/route_guard.dart';
import '../../providers/auth_provider.dart';
import 'widgets/public_header.dart';
import 'widgets/public_hero_banner.dart';
import 'widgets/vision_mission_section.dart';
import 'widgets/programs_batches_section.dart';
import 'widgets/faculty_showcase_section.dart';
import 'widgets/contact_location_footer.dart';
import 'widgets/faculty_management_dialog.dart';
import 'widgets/public_mobile_app_view.dart';
import '../../widgets/public_curved_bottom_nav_bar.dart';
import '../../widgets/campus_events_section.dart';
import '../../widgets/student_achievements_section.dart';
import '../../services/app_update_service.dart';
import 'utils/public_link_utils.dart';

class PublicHomeScreen extends StatefulWidget {
  final bool isAdminPreview;

  const PublicHomeScreen({
    super.key,
    this.isAdminPreview = false,
  });

  @override
  State<PublicHomeScreen> createState() => _PublicHomeScreenState();
}

class _PublicHomeScreenState extends State<PublicHomeScreen> {
  final ScrollController _scrollController = ScrollController();

  final GlobalKey _aboutKey = GlobalKey();
  final GlobalKey _programsKey = GlobalKey();
  final GlobalKey _eventsKey = GlobalKey();
  final GlobalKey _facultyKey = GlobalKey();
  final GlobalKey _contactKey = GlobalKey();

  bool _showBackToTop = false;
  bool _forceWebView = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateService.checkForUpdateIfNeeded(context);
      }
    });
  }

  void _onScroll() {
    if (_scrollController.offset > 400 && !_showBackToTop) {
      setState(() => _showBackToTop = true);
    } else if (_scrollController.offset <= 400 && _showBackToTop) {
      setState(() => _showBackToTop = false);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToKey(GlobalKey key) {
    final context = key.currentContext;
    if (context != null) {
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
        alignment: 0.05,
      );
    }
  }

  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }

  void _openManageFaculty() {
    FacultyManagementDialog.show(context);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(width) || width < 800;

    bool isAdminSession = widget.isAdminPreview;
    bool isTeacherSession = false;
    bool isStudentSession = false;
    try {
      final authProvider = Provider.of<AuthProvider>(context);
      if (authProvider.currentUser?.isAdmin == true) {
        isAdminSession = true;
      } else if (authProvider.currentUser?.isTeacher == true && !widget.isAdminPreview) {
        isTeacherSession = true;
      } else if (authProvider.currentUser?.isStudent == true && !widget.isAdminPreview) {
        isStudentSession = true;
      }
    } catch (_) {}

    void returnToAdmin() {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.adminDashboard, (r) => false);
      }
    }

    void returnToTeacher() {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.teacherDashboard, (r) => false);
      }
    }

    void returnToStudent() {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.studentDashboard, (r) => false);
      }
    }

    // Automatically render native Mobile App UI on mobile devices/APK
    if (isMobile && !_forceWebView) {
      return PublicMobileAppView(
        isAdminPreview: isAdminSession,
        onSwitchToWebView: () => setState(() => _forceWebView = true),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.softBg,
      // Modern Curved Notched Bottom Navigation Bar on mobile view
      bottomNavigationBar: (isMobile && _forceWebView)
          ? PublicCurvedBottomNavBar(
              currentIndex: 0,
              avatarUrl: Provider.of<AuthProvider>(context, listen: false).currentUser?.photoUrl,
              onTabSelected: (idx) {
                if (idx == 0) _scrollToTop();
                if (idx == 1) _scrollToKey(_eventsKey);
                if (idx == 2) _scrollToKey(_facultyKey);
                if (idx == 3) _scrollToKey(_aboutKey);
              },
              onProfileTap: () {
                if (isAdminSession) {
                  returnToAdmin();
                  return;
                }
                if (isTeacherSession) {
                  returnToTeacher();
                  return;
                }
                final authProvider = Provider.of<AuthProvider>(context, listen: false);
                final user = authProvider.currentUser;
                if (user != null) {
                  if (user.isAdmin) {
                    returnToAdmin();
                  } else if (user.isTeacher) {
                    returnToTeacher();
                  } else if (user.isStudent) {
                    returnToStudent();
                  } else {
                    Navigator.pushNamed(context, AppRoutes.login);
                  }
                } else {
                  Navigator.pushNamed(context, AppRoutes.login);
                }
              },
            )
          : null,
      // Custom Sticky Header
      appBar: PublicHeader(
        isAdminSession: isAdminSession,
        onReturnToAdmin: returnToAdmin,
        isTeacherSession: isTeacherSession,
        onReturnToTeacher: returnToTeacher,
        isStudentSession: isStudentSession,
        onReturnToStudent: returnToStudent,
        onAboutTap: () => _scrollToKey(_aboutKey),
        onProgramsTap: () => _scrollToKey(_programsKey),
        onFacultyTap: () => _scrollToKey(_facultyKey),
        onContactTap: () => _scrollToKey(_contactKey),
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        physics: const ClampingScrollPhysics(),
        child: Column(
          children: [
            // Admin Preview Mode Notice Banner
            if (isAdminSession)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: const BoxDecoration(
                  color: Color(0xFF1D4314),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.admin_panel_settings_rounded, size: 16, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      'Admin Preview Mode • Actively Logged In',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 14),
                    InkWell(
                      onTap: returnToAdmin,
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Return to Dashboard',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_rounded, size: 12, color: Colors.white),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 1. Hero Banner
            PublicHeroBanner(
              isAdminSession: isAdminSession,
              onExploreProgramsTap: () => _scrollToKey(_programsKey),
            ),

            // 2. Vision & Mission Cards
            Container(
              key: _aboutKey,
              child: const VisionMissionSection(),
            ),

            // 3. Dynamic Academic Programs & Batches
            Container(
              key: _programsKey,
              child: const ProgramsBatchesSection(),
            ),

            // 3.5. Campus Events & Fest Carousel
            Container(
              key: _eventsKey,
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: const CampusEventsSection(
                padding: EdgeInsets.symmetric(horizontal: 24),
              ),
            ),

            // 3.7. Student Achievements Showcase Carousel (auto-hidden when empty)
            const StudentAchievementsSection(
              padding: EdgeInsets.symmetric(horizontal: 24),
              sectionMargin: EdgeInsets.only(bottom: 28),
            ),

            // 4. Faculty / Mudarris Showcase
            Container(
              key: _facultyKey,
              child: FacultyShowcaseSection(
                onManageFacultyTap: _openManageFaculty,
              ),
            ),

            // 5. Quick Contact & Location Footer
            Container(
              key: _contactKey,
              child: ContactLocationFooter(
                onBackToTop: _scrollToTop,
              ),
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: (isMobile && _forceWebView)
          ? FloatingActionButtonLocation.centerDocked
          : null,
      // Floating WhatsApp / Contact & Center Docked FAB on mobile
      floatingActionButton: (isMobile && _forceWebView)
          ? PublicCurvedNavFab(
              onTap: () => showPublicQuickActionsSheet(
                context,
                onSelectTab: (idx) {
                  if (idx == 0) _scrollToTop();
                  if (idx == 1) _scrollToKey(_eventsKey);
                  if (idx == 2) _scrollToKey(_facultyKey);
                  if (idx == 3) _scrollToKey(_aboutKey);
                },
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Back to Top button
                if (_showBackToTop) ...[
                  FloatingActionButton.small(
                    heroTag: 'fab_scroll_top',
                    onPressed: _scrollToTop,
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.forestGreen,
                    elevation: 3,
                    tooltip: 'Back to top',
                    child: const Icon(Icons.arrow_upward_rounded, size: 20),
                  ),
                  const SizedBox(height: 10),
                ],

                // Quick WhatsApp Floating Button
                FloatingActionButton.extended(
                  heroTag: 'fab_whatsapp_contact',
                  onPressed: () => PublicLinkUtils.openWhatsApp(context),
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.white,
                  elevation: 4,
                  icon: const Icon(Icons.chat_bubble_rounded, size: 20),
                  label: Text(
                    'WhatsApp Us',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
