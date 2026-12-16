import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/top_app_bar.dart';
import '../../widgets/sidebar_navigation.dart';
import '../../widgets/floating_bottom_nav_bar.dart';
import '../../services/app_update_service.dart';
import '../../services/firestore_service.dart';
import 'admin_dashboard_screen.dart';
import 'classes_screen.dart';
import 'admin_attendance_screen.dart';
import 'students_screen.dart';
import 'widgets/banner_management_dialog.dart';

class AdminShellScreen extends StatefulWidget {
  final int initialIndex;
  final String? title;
  final String? activeRoute;
  final Widget? child;

  const AdminShellScreen({
    super.key,
    this.initialIndex = 0,
    this.title,
    this.activeRoute,
    this.child,
  });

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  late int _currentIndex;

  static const List<FloatingNavItem> _navItems = [
    FloatingNavItem(
      icon: Icons.grid_view_rounded,
      label: 'Dashboard',
    ),
    FloatingNavItem(
      icon: Icons.calendar_month_outlined,
      label: 'Classes',
    ),
    FloatingNavItem(
      icon: Icons.fact_check_outlined,
      label: 'Attendance',
    ),
    FloatingNavItem(
      icon: Icons.people_alt_outlined,
      label: 'Students',
    ),
    FloatingNavItem(
      icon: Icons.widgets_outlined,
      label: 'More',
    ),
  ];

  static const List<String> _tabTitles = [
    'Admin Dashboard',
    'Class Management',
    'Attendance Inspector',
    'Student Roster',
    'Administrative Services',
  ];

  static const List<String> _tabRoutes = [
    AppRoutes.adminDashboard,
    AppRoutes.adminClasses,
    AppRoutes.adminAttendance,
    AppRoutes.adminStudents,
  ];

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _currentIndex = _resolveInitialIndex();
    _pages = const [
      AdminDashboardScreen(embedded: true),
      ClassesScreen(embedded: true),
      AdminAttendanceScreen(embedded: true),
      StudentsScreen(embedded: true),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateService.checkForUpdateIfNeeded(context);
        FirestoreService().syncUsernameLookupIfAdmin();
      }
    });
  }

  int _resolveInitialIndex() {
    if (widget.activeRoute != null) {
      switch (widget.activeRoute) {
        case AppRoutes.adminDashboard:
          return 0;
        case AppRoutes.adminClasses:
          return 1;
        case AppRoutes.adminAttendance:
          return 2;
        case AppRoutes.adminStudents:
          return 3;
        case AppRoutes.adminTeachers:
        case AppRoutes.adminBatches:
        case AppRoutes.adminMarks:
        case AppRoutes.adminReports:
        case AppRoutes.adminEvents:
        case AppRoutes.adminAchievements:
        case AppRoutes.adminDailyReport:
        case AppRoutes.adminProjects:
        case AppRoutes.adminSettings:
          return 4; // 'More'
      }
    }
    return widget.initialIndex.clamp(0, 4);
  }

  @override
  void didUpdateWidget(covariant AdminShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex || widget.activeRoute != oldWidget.activeRoute) {
      final newIndex = _resolveInitialIndex();
      if (newIndex != _currentIndex) {
        setState(() {
          _currentIndex = newIndex;
        });
      }
    }
  }

  void _onTabTapped(int index) {
    if (index == 4) {
      // Tap on 'More' tab: Open the modern bottom sheet modal
      _showMoreBottomSheet(context);
      return;
    }

    if (widget.child != null) {
      // If a dedicated child is currently being rendered (e.g. from TeachersScreen),
      // switch to the requested core tab via named route
      final targetRoute = _tabRoutes[index];
      if (widget.activeRoute != targetRoute) {
        Navigator.pushReplacementNamed(context, targetRoute);
      }
      return;
    }

    // Inside the shell with IndexedStack
    if (_currentIndex != index) {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  void _showMoreBottomSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return _AdminMoreBottomSheet(
          activeRoute: widget.activeRoute,
          onNavigate: (route) {
            Navigator.pop(sheetContext);
            if (route == '_banner_manager_') {
              BannerManagementDialog.show(context);
            } else if (route == AppRoutes.publicLanding || route == '/public_home') {
              Navigator.pushNamed(context, AppRoutes.publicLanding);
            } else if (widget.activeRoute != route) {
              Navigator.pushReplacementNamed(context, route);
            }
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final showSidebar = ResponsiveUtils.showSidebar(width);
    final isDetailView = widget.child != null;
    final currentTitle = widget.title ?? _tabTitles[_currentIndex.clamp(0, _tabTitles.length - 1)];
    final currentActiveRoute = widget.activeRoute ?? (_currentIndex < _tabRoutes.length ? _tabRoutes[_currentIndex] : AppRoutes.adminDashboard);

    return Scaffold(
      backgroundColor: AppTheme.bgLight,
      // 1. Remove side drawer on mobile
      drawer: null,
      body: SafeArea(
        bottom: false,
        child: Row(
          children: [
            // Sidebar for desktop and wide tablet screens only
            if (showSidebar) SidebarNavigation(activeRoute: currentActiveRoute),
            Expanded(
              child: Column(
                children: [
                  // Clean top AppBar without hamburger menu icon
                  CustomTopAppBar(
                    title: currentTitle,
                    onMenuPressed: null,
                  ),
                  Expanded(
                    child: Container(
                      color: AppTheme.bgLight,
                      child: isDetailView
                          ? widget.child!
                          : IndexedStack(
                              index: _currentIndex.clamp(0, 3),
                              children: _pages,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      // 2. White rounded bottom navigation bar on mobile
      bottomNavigationBar: showSidebar
          ? null
          : FloatingBottomNavBar(
              currentIndex: _currentIndex,
              onTap: _onTabTapped,
              items: _navItems,
            ),
    );
  }
}

/// A modern, clean modal bottom sheet showing the remaining admin features
class _AdminMoreBottomSheet extends StatelessWidget {
  final String? activeRoute;
  final ValueChanged<String> onNavigate;

  const _AdminMoreBottomSheet({
    required this.activeRoute,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    const items = [
      _MoreItemData(
        title: 'Public Website / Landing Page',
        subtitle: 'Preview visitor home screen',
        icon: Icons.home_outlined,
        route: AppRoutes.publicLanding,
        badge: 'PUBLIC',
        accentColor: Color(0xFF1D4314),
      ),
      _MoreItemData(
        title: 'Daily Report',
        subtitle: 'Daily activity tracker & weekly Sulook',
        icon: Icons.assignment_turned_in_rounded,
        route: AppRoutes.adminDailyReport,
        badge: 'REPORT',
        accentColor: Color(0xFF1D4314),
      ),
      _MoreItemData(
        title: 'Projects & Assignments',
        subtitle: 'Assign tasks, grade submissions & PDF reports',
        icon: Icons.work_outline_rounded,
        route: AppRoutes.adminProjects,
        badge: 'PROJECTS',
        accentColor: Color(0xFF1D4314),
      ),
      _MoreItemData(
        title: 'Banner / Media Manager',
        subtitle: 'Upload hero banner videos & YouTube links',
        icon: Icons.video_collection_rounded,
        route: '_banner_manager_',
        badge: 'MEDIA',
        accentColor: Color(0xFF1D4314),
      ),
      _MoreItemData(
        title: 'Events & Fest',
        subtitle: 'Campus fests, seminars & photo galleries',
        icon: Icons.celebration_rounded,
        route: AppRoutes.adminEvents,
        badge: 'EVENTS',
        accentColor: Color(0xFF1D4314),
      ),
      _MoreItemData(
        title: 'Student Achievements',
        subtitle: 'Honors, Hifz ranks & award showcase',
        icon: Icons.emoji_events_rounded,
        route: AppRoutes.adminAchievements,
        badge: 'ACHIEVEMENTS',
        accentColor: Color(0xFF1D4314),
      ),
      _MoreItemData(
        title: 'Teachers',
        subtitle: 'Faculty directory, status & profiles',
        icon: Icons.person_search_rounded,
        route: AppRoutes.adminTeachers,
        badge: 'FACULTY',
        accentColor: Color(0xFF0F766E),
      ),
      _MoreItemData(
        title: 'Batches',
        subtitle: 'Academic cohorts & student groups',
        icon: Icons.auto_awesome_motion_rounded,
        route: AppRoutes.adminBatches,
        badge: 'CLASSES',
        accentColor: Color(0xFF4338CA),
      ),
      _MoreItemData(
        title: 'Student Marks',
        subtitle: 'Assessment grades & exam performance',
        icon: Icons.grade_rounded,
        route: AppRoutes.adminMarks,
        badge: 'MARKS',
        accentColor: Color(0xFFD97706),
      ),
      _MoreItemData(
        title: 'Attendance Reports',
        subtitle: 'Audit summaries, statistics & logs',
        icon: Icons.analytics_rounded,
        route: AppRoutes.adminReports,
        badge: 'REPORTS',
        accentColor: Color(0xFF0284C7),
      ),
      _MoreItemData(
        title: 'System Settings',
        subtitle: 'App configuration & academic preferences',
        icon: Icons.settings_rounded,
        route: AppRoutes.adminSettings,
        badge: 'SETTINGS',
        accentColor: Color(0xFF475569),
      ),
    ];

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 24,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        bottom: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top drag indicator pill
              Center(
                child: Container(
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Sheet header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.widgets_rounded,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'More Admin Modules',
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Institutional management & records',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: AppTheme.textSecondary, size: 22),
                    splashRadius: 20,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Module list
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: items.map((item) {
                final isSelected = activeRoute == item.route;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onNavigate(item.route);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.primaryTint
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.primary.withValues(alpha: 0.35)
                              : AppTheme.borderLight,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: item.accentColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              item.icon,
                              color: item.accentColor,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 14.5,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                          color: isSelected ? AppTheme.primary : AppTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: item.accentColor.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.badge,
                                        style: GoogleFonts.inter(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                          color: item.accentColor,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.subtitle,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: isSelected ? AppTheme.primary : AppTheme.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // Logout tile
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  HapticFeedback.lightImpact();
                  Navigator.pop(context);
                  await authProvider.logout();
                  if (context.mounted) {
                    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (route) => false);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                  decoration: BoxDecoration(
                    color: AppTheme.danger.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.danger.withValues(alpha: 0.18)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.logout_rounded, color: AppTheme.danger, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Sign Out of Admin Console',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreItemData {
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
  final String badge;
  final Color accentColor;

  const _MoreItemData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    required this.badge,
    required this.accentColor,
  });
}
