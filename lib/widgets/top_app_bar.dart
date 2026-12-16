import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';
import '../utils/cloudinary_utils.dart';
import 'public_home_icon_button.dart';

class CustomTopAppBar extends StatefulWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback? onMenuPressed;
  final String? photoUrl;

  const CustomTopAppBar({
    super.key,
    required this.title,
    this.onMenuPressed,
    this.photoUrl,
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  State<CustomTopAppBar> createState() => _CustomTopAppBarState();
}

class _CustomTopAppBarState extends State<CustomTopAppBar> {
  late Timer _timer;
  late DateTime _currentTime;

  @override
  void initState() {
    super.initState();
    _currentTime = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _currentTime = DateTime.now();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final effectivePhotoUrl = (widget.photoUrl != null && widget.photoUrl!.trim().isNotEmpty)
        ? widget.photoUrl!.trim()
        : (user?.photoUrl != null && user!.photoUrl!.trim().isNotEmpty ? user.photoUrl!.trim() : null);
    final width = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(width);
    final isTablet = ResponsiveUtils.isTablet(width);
    final formattedDateTime = DateFormat('dd MMM yyyy • hh:mm a').format(_currentTime);
    final formattedCompactDateTime = DateFormat('dd MMM • hh:mm a').format(_currentTime);

    if (!isMobile) {
      return Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            bottom: BorderSide(color: AppTheme.borderLight, width: 1),
          ),
        ),
        child: Row(
          children: [
            // Back button (sub-screens) or Menu icon (if explicitly provided)
            if (Navigator.canPop(context)) ...[
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary, size: 22),
                onPressed: () => Navigator.pop(context),
                tooltip: 'Back',
                splashRadius: 22,
              ),
              const SizedBox(width: 4),
            ] else if (widget.onMenuPressed != null) ...[
              IconButton(
                icon: const Icon(Icons.menu_rounded, color: AppTheme.textPrimary, size: 24),
                onPressed: widget.onMenuPressed,
                tooltip: 'Navigation Menu',
                splashRadius: 22,
              ),
              const SizedBox(width: 4),
            ],

            // Page title
            Flexible(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const Spacer(),

            // Live Current Time display badge — desktop
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: AppTheme.primaryTint,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.primary.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppTheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.access_time_rounded, size: 14, color: AppTheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    isTablet ? formattedCompactDateTime : formattedDateTime,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),

            // Public Website Preview Button
            Tooltip(
              message: 'Go to Public Landing Page',
              child: InkWell(
                onTap: () {
                  Navigator.pushNamed(context, AppRoutes.publicLanding);
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppTheme.mintAccent,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.forestGreen.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.home_outlined, size: 20, color: AppTheme.forestGreen),
                      const SizedBox(width: 6),
                      Text(
                        'View Website',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.forestGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),

            // Avatar + name (desktop)
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFF1D4225),
              backgroundImage: (effectivePhotoUrl != null && effectivePhotoUrl.isNotEmpty)
                  ? NetworkImage(optimizeCloudinaryUrl(effectivePhotoUrl, width: 300))
                  : null,
              onBackgroundImageError: (effectivePhotoUrl != null && effectivePhotoUrl.isNotEmpty)
                  ? (exception, stackTrace) {
                      if (kDebugMode) {
                        debugPrint('TopAppBar avatar image error: $exception');
                      }
                    }
                  : null,
              child: (effectivePhotoUrl == null || effectivePhotoUrl.isEmpty)
                  ? Text(
                      user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'U',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    )
                  : null,
            ),

            const SizedBox(width: 10),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user?.name ?? (user?.role == 'teacher' ? 'Ustadh Abdul Rahman' : 'Administrator'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: user?.isAdmin == true ? AppTheme.primaryTint : AppTheme.secondary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    user?.role.toUpperCase() ?? 'ADMIN',
                    style: GoogleFonts.inter(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: user?.isAdmin == true ? AppTheme.primary : AppTheme.secondary,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(width: 6),
            // Logout icon
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: AppTheme.danger, size: 20),
              tooltip: 'Sign Out',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () async {
                await authProvider.logout();
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (route) => false);
                }
              },
            ),
          ],
        ),
      );
    }

    // Mobile Layout: Clean AppBar row + Compact responsive info strip
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppTheme.borderLight, width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Top bar with Title & Avatar / Logout
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                // Back button (sub-screens) or Menu icon (if explicitly provided)
                if (Navigator.canPop(context)) ...[
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary, size: 22),
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Back',
                    splashRadius: 22,
                  ),
                  const SizedBox(width: 4),
                ] else if (widget.onMenuPressed != null) ...[
                  IconButton(
                    icon: const Icon(Icons.menu_rounded, color: AppTheme.textPrimary, size: 24),
                    onPressed: widget.onMenuPressed,
                    tooltip: 'Navigation Menu',
                    splashRadius: 22,
                  ),
                  const SizedBox(width: 4),
                ],

                // Page title
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                // Public View / Website button
                PublicHomeIconButton(
                  onTap: () {
                    Navigator.pushNamed(context, AppRoutes.publicLanding);
                  },
                ),
                const SizedBox(width: 8),

                // Teacher Avatar with tap popup/dropdown
                PopupMenuButton<String>(
                  tooltip: 'Account info',
                  offset: const Offset(0, 42),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: const Color(0xFF1D4225),
                    backgroundImage: (effectivePhotoUrl != null && effectivePhotoUrl.isNotEmpty)
                        ? NetworkImage(optimizeCloudinaryUrl(effectivePhotoUrl, width: 300))
                        : null,
                    onBackgroundImageError: (effectivePhotoUrl != null && effectivePhotoUrl.isNotEmpty)
                        ? (exception, stackTrace) {
                            if (kDebugMode) {
                              debugPrint('TopAppBar mobile avatar image error: $exception');
                            }
                          }
                        : null,
                    child: (effectivePhotoUrl == null || effectivePhotoUrl.isEmpty)
                        ? Text(
                            user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'U',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          )
                        : null,
                  ),
                  onSelected: (action) async {
                    if (action == 'logout') {
                      await authProvider.logout();
                      if (context.mounted) {
                        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (route) => false);
                      }
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      enabled: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            user?.name ?? (user?.role == 'teacher' ? 'Ustadh Abdul Rahman' : 'Administrator'),
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: user?.isAdmin == true
                                  ? AppTheme.primaryTint
                                  : AppTheme.secondary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              user?.role.toUpperCase() ?? 'TEACHER',
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: user?.isAdmin == true ? AppTheme.primary : AppTheme.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem<String>(
                      value: 'logout',
                      child: Row(
                        children: [
                          Icon(Icons.logout_rounded, color: AppTheme.danger, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Sign Out',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(width: 4),

                // Quick Logout icon
                IconButton(
                  icon: const Icon(Icons.logout_rounded, color: AppTheme.danger, size: 20),
                  tooltip: 'Sign Out',
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(),
                  onPressed: () async {
                    await authProvider.logout();
                    if (context.mounted) {
                      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (route) => false);
                    }
                  },
                ),
              ],
            ),
          ),

          // Row 2: Compact responsive info strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              border: Border(
                top: BorderSide(color: AppTheme.borderLight.withValues(alpha: 0.7), width: 1),
              ),
            ),
            child: Row(
              children: [
                // Teacher Name & Role
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.person_outline_rounded, size: 14, color: AppTheme.textSecondary),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          user?.name ?? (user?.role == 'teacher' ? 'Ustadh Abdul Rahman' : 'Administrator'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: user?.isAdmin == true
                              ? AppTheme.primaryTint
                              : AppTheme.secondary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          user?.role.toUpperCase() ?? 'TEACHER',
                          style: GoogleFonts.inter(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: user?.isAdmin == true ? AppTheme.primary : AppTheme.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Live Date & Time Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTint,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.primary.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppTheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(Icons.access_time_rounded, size: 12, color: AppTheme.primary),
                      const SizedBox(width: 4),
                      Text(
                        width < 390 ? formattedCompactDateTime : formattedDateTime,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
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
