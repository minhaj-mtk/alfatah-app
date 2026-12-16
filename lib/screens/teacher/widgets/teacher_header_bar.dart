import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../providers/auth_provider.dart';
import '../../../core/route_guard.dart';
import '../../../utils/cloudinary_utils.dart';
import '../../../widgets/public_home_icon_button.dart';
import '../../public/public_home_screen.dart';
import '../teacher_theme.dart';

/// Top Header & Live Indicator Bar matching the Google Stitch HTML & Screenshot layout.
///
/// Features:
/// - Title Row:
///   - Left: Rounded accent vertical bar (`width: 5`, `height: 20`, `color: Color(0xFF1D4225)`)
///     followed by "Teacher Dashboard" (`fontSize: 20`, `fontWeight: FontWeight.w800`, `color: Color(0xFF0F172A)`).
///   - Right:
///     * Notification bell button with active green status dot.
///     * Avatar circular badge (`radius: 18`, initials "U" or network photo) with online dot at bottom right.
///     * Outlined minimalist logout button (`Icons.logout_rounded`, soft hover tint).
/// - Sub-bar:
///   - Left: "Ustadh Abdul Rahman" (`fontWeight: FontWeight.w700`) + pill badge "TEACHER"
///     (`backgroundColor: Color(0xFFD1FAE5)`, `textColor: Color(0xFF065F46)`).
///   - Right: Live status pill (`Color(0xFFFFFFFF)`) containing pulsing green dot + live formatted timestamp
///     (e.g., `● 30 Sep 2026 • 02:15 PM`).
class TeacherHeaderBar extends StatefulWidget {
  final String title;
  final String? photoUrl;
  final VoidCallback? onNotificationTap;
  final bool? showBackButton;
  final VoidCallback? onBackPressed;

  const TeacherHeaderBar({
    super.key,
    this.title = 'Teacher Dashboard',
    this.photoUrl,
    this.onNotificationTap,
    this.showBackButton,
    this.onBackPressed,
  });

  @override
  State<TeacherHeaderBar> createState() => _TeacherHeaderBarState();
}

class _TeacherHeaderBarState extends State<TeacherHeaderBar>
    with SingleTickerProviderStateMixin {
  late Timer _clockTimer;
  late DateTime _currentTime;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _currentTime = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _currentTime = DateTime.now();
        });
      }
    });

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.35, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _showNotificationSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.80,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: TeacherTheme.accentPillBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.notifications_active_rounded,
                          color: TeacherTheme.forestDeepGreen,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Notifications',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: TeacherTheme.forestDeepGreen,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Live Sync',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: TeacherTheme.accentPillBg,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.event_available_rounded,
                        color: TeacherTheme.forestDeepGreen,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      'Daily Attendance Ready',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: TeacherTheme.textDarkSlate,
                      ),
                    ),
                    subtitle: Text(
                      'Today\'s sessions are loaded and ready for marking.',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12, color: TeacherTheme.textSecondary),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF7ED),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.star_rounded,
                        color: TeacherTheme.activeGold,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      'Exam Marks Portal Open',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: TeacherTheme.textDarkSlate,
                      ),
                    ),
                    subtitle: Text(
                      'Term evaluation marks can be entered directly from dashboard.',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12, color: TeacherTheme.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    final isAdmin = user?.isAdmin ?? false;
    String teacherDisplayName = isAdmin ? 'Administrator' : 'Teacher';
    if (user?.name != null && user!.name.trim().isNotEmpty) {
      final raw = user.name.trim();
      if (isAdmin ||
          raw.toLowerCase().startsWith('ustadh') ||
          raw.toLowerCase().startsWith('sheikh') ||
          raw.toLowerCase().startsWith('teacher')) {
        teacherDisplayName = raw;
      } else {
        teacherDisplayName = 'Ustadh $raw';
      }
    }

    final effectivePhotoUrl = (widget.photoUrl != null && widget.photoUrl!.trim().isNotEmpty)
        ? widget.photoUrl!.trim()
        : (user?.photoUrl != null && user!.photoUrl!.trim().isNotEmpty ? user.photoUrl!.trim() : null);

    final initial = user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'U';
    final screenWidth = MediaQuery.of(context).size.width;
    final formattedTime = screenWidth < 380
        ? DateFormat('hh:mm a').format(_currentTime)
        : (screenWidth < 460
            ? DateFormat('dd MMM • hh:mm a').format(_currentTime)
            : DateFormat('dd MMM yyyy • hh:mm a').format(_currentTime));

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.70),
        border: Border(
          bottom: BorderSide(
            color: TeacherTheme.forestDeepGreen.withValues(alpha: 0.05),
            width: 1,
          ),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth < 380 ? 12 : 16,
        vertical: 10,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ─── TITLE & ACTION ROW ────────────────────────────────────────────
          Row(
            children: [
              if (widget.showBackButton == true || (widget.showBackButton == null && Navigator.canPop(context))) ...[
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: TeacherTheme.textDarkSlate, size: 20),
                  style: IconButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.all(4),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: widget.onBackPressed ?? () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                ),
                SizedBox(width: screenWidth < 380 ? 4 : 8),
              ],
              // Left mini green pill accent + Title
              Container(
                width: 5,
                height: 20,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      TeacherTheme.forestDark,
                      TeacherTheme.forestDeepGreen,
                      
                    ],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              SizedBox(width: screenWidth < 380 ? 8 : 10),
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: screenWidth < 380 ? 16.5 : 20,
                    fontWeight: FontWeight.w800,
                    color: TeacherTheme.textDarkSlate,
                    letterSpacing: -0.4,
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Action Badges
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 0. Landing Page Navigation Button
                  PublicHomeIconButton(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PublicHomeScreen(),
                        ),
                      );
                    },
                  ),

                  const SizedBox(width: 8),

                  // 1. Notification Bell
                  GestureDetector(
                    onTap: () {
                      if (widget.onNotificationTap != null) {
                        widget.onNotificationTap!();
                      } else {
                        _showNotificationSheet(context);
                      }
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.90),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFE2E8F0).withValues(alpha: 0.70),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 6,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Icon(
                            Icons.notifications_none_rounded,
                            size: 19,
                            color: Color(0xFF475569),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 1.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // 2. User Avatar Badge
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          TeacherTheme.forestDark,
                          TeacherTheme.forestDeepGreen,
                          TeacherTheme.forestBlack,
                        ],
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: TeacherTheme.forestDeepest.withValues(alpha: 0.20),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Center(
                          child: (effectivePhotoUrl != null && effectivePhotoUrl.isNotEmpty)
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Image.network(
                                    optimizeCloudinaryUrl(effectivePhotoUrl, width: 300),
                                    width: 36,
                                    height: 36,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Text(
                                      initial,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                )
                              : Text(
                                  initial,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                        Positioned(
                          bottom: -0.5,
                          right: -0.5,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  // 3. Minimalist Logout Button
                  Semantics(
                    button: true,
                    label: 'Sign Out',
                    child: Tooltip(
                      message: 'Sign Out',
                      child: GestureDetector(
                        onTap: () async {
                          await authProvider.logout();
                          if (context.mounted) {
                            Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (r) => false);
                          }
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.80),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFE2E8F0).withValues(alpha: 0.70),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 6,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.logout_rounded,
                              size: 18,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 11),

          // ─── SUB-BAR: TEACHER NAME & ROLE + LIVE TIME PILL ─────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left: "Ustadh Abdul Rahman" + "TEACHER" pill badge
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        teacherDisplayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E293B),
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD1FAE5),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFA7F3D0).withValues(alpha: 0.8),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        isAdmin ? 'ADMIN' : 'TEACHER',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF065F46),
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Right: Live Status Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: TeacherTheme.forestDeepGreen.withValues(alpha: 0.10),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, child) {
                        return Opacity(
                          opacity: _pulseAnimation.value,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: Color(0xFF10B981),
                              shape: BoxShape.circle,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 6),
                    Text(
                      formattedTime,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF334155),
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),

            ],
          ),
        ],
      ),
    );
  }
}

