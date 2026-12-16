import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../../../core/route_guard.dart';
import '../../../core/responsive_utils.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/app_logo.dart';

class PublicHeader extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback? onAboutTap;
  final VoidCallback? onProgramsTap;
  final VoidCallback? onFacultyTap;
  final VoidCallback? onContactTap;
  final bool isAdminSession;
  final VoidCallback? onReturnToAdmin;
  final bool isTeacherSession;
  final VoidCallback? onReturnToTeacher;
  final bool isStudentSession;
  final VoidCallback? onReturnToStudent;

  const PublicHeader({
    super.key,
    this.onAboutTap,
    this.onProgramsTap,
    this.onFacultyTap,
    this.onContactTap,
    this.isAdminSession = false,
    this.onReturnToAdmin,
    this.isTeacherSession = false,
    this.onReturnToTeacher,
    this.isStudentSession = false,
    this.onReturnToStudent,
  });

  @override
  Size get preferredSize => const Size.fromHeight(74);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(width);
    final isSmall = ResponsiveUtils.isSmallMobile(width);

    return Container(
      height: preferredSize.height,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: AppTheme.forestGreen.withValues(alpha: 0.12),
            width: 1.2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isSmall ? 12 : (isMobile ? 16 : 32),
            vertical: 8,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ==================== LEFT: LOGO & ARABIC EMBLEM ====================
              Expanded(
                flex: width >= 960 ? 0 : 1,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    onTap: () {
                      // Scroll to top or reload
                      if (Navigator.canPop(context)) {
                        Navigator.popUntil(context, (r) => r.isFirst);
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Brand Logo Icon
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppTheme.mintAccent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppTheme.forestGreen.withValues(alpha: 0.2),
                              width: 1.2,
                            ),
                          ),
                          child: AppLogo(
                            height: isSmall ? 32 : 38,
                            width: isSmall ? 32 : 38,
                            variant: LogoVariant.iconOnly,
                          ),
                        ),
                        SizedBox(width: isSmall ? 8 : 10),

                        // Institution Typography / Arabic Emblem
                        Flexible(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Arabic Emblem / Title
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      AppConstants.arabicName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.amiri(
                                        fontSize: isSmall ? 15 : 18,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.forestGreen,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                  if (!isSmall) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: AppTheme.mintAccent,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'DARS',
                                        style: GoogleFonts.inter(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.forestGreen,
                                          letterSpacing: 1.2,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),

                              // English Title & Campus
                              Text(
                                isSmall ? 'Al Fatah Dars' : AppConstants.appFullName,
                                style: GoogleFonts.outfit(
                                  fontSize: isSmall ? 11 : 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                  letterSpacing: 0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              SizedBox(width: isSmall ? 8 : 12),

              // ==================== CENTER: DESKTOP NAV PILLS ====================
              if (width >= 960) ...[
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _NavTextButton(
                            label: 'About & Vision',
                            icon: Icons.lightbulb_outline_rounded,
                            onTap: onAboutTap,
                          ),
                          _NavTextButton(
                            label: 'Academic Programs',
                            icon: Icons.school_outlined,
                            onTap: onProgramsTap,
                          ),
                          _NavTextButton(
                            label: 'Faculty & Mudarris',
                            icon: Icons.group_outlined,
                            onTap: onFacultyTap,
                          ),
                          _NavTextButton(
                            label: 'Contact & Location',
                            icon: Icons.location_on_outlined,
                            onTap: onContactTap,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],

              // ==================== RIGHT: SLEEK ELEVATED BUTTON ====================
              Builder(
                builder: (context) {
                  bool isAdmin = isAdminSession;
                  bool isTeacher = isTeacherSession;
                  bool isStudent = isStudentSession;
                  try {
                    final auth = Provider.of<AuthProvider>(context, listen: false);
                    if (auth.currentUser?.isAdmin == true) {
                      isAdmin = true;
                    } else if (auth.currentUser?.isTeacher == true && !isAdmin) {
                      isTeacher = true;
                    } else if (auth.currentUser?.isStudent == true && !isAdmin && !isTeacher) {
                      isStudent = true;
                    }
                  } catch (_) {}

                  return ElevatedButton(
                    onPressed: () {
                      if (isAdmin) {
                        if (onReturnToAdmin != null) {
                          onReturnToAdmin!();
                        } else if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        } else {
                          Navigator.pushNamedAndRemoveUntil(context, AppRoutes.adminDashboard, (r) => false);
                        }
                      } else if (isTeacher) {
                        if (onReturnToTeacher != null) {
                          onReturnToTeacher!();
                        } else if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        } else {
                          Navigator.pushNamedAndRemoveUntil(context, AppRoutes.teacherDashboard, (r) => false);
                        }
                      } else if (isStudent) {
                        if (onReturnToStudent != null) {
                          onReturnToStudent!();
                        } else if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        } else {
                          Navigator.pushNamedAndRemoveUntil(context, AppRoutes.studentDashboard, (r) => false);
                        }
                      } else {
                        Navigator.pushNamed(context, AppRoutes.login);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1D4314),
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shadowColor: const Color(0xFF1D4314).withValues(alpha: 0.4),
                      padding: EdgeInsets.symmetric(
                        horizontal: isSmall ? 10 : 20,
                        vertical: isSmall ? 9 : 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isAdmin
                              ? Icons.admin_panel_settings_rounded
                              : (isTeacher
                                  ? Icons.dashboard_rounded
                                  : (isStudent ? Icons.school_rounded : Icons.lock_open_rounded)),
                          size: isSmall ? 14 : 16,
                          color: Colors.white,
                        ),
                        SizedBox(width: isSmall ? 5 : 8),
                        Flexible(
                          child: Text(
                            isAdmin
                                ? (isSmall ? 'Admin' : 'Back to Admin Console')
                                : (isTeacher
                                    ? (isSmall ? 'Portal' : 'Back to Teacher Portal')
                                    : (isStudent
                                        ? (isSmall ? 'Portal' : 'Back to Student Portal')
                                        : 'Portal Login')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: isSmall ? 11.5 : 13,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        if (!isSmall) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: Colors.white70,
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTextButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  const _NavTextButton({
    required this.label,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: AppTheme.forestGreen),
        label: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }
}
