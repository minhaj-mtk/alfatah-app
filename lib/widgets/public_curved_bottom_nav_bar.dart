import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/route_guard.dart';
import '../utils/cloudinary_utils.dart';
import '../providers/auth_provider.dart';
import '../screens/public/utils/public_link_utils.dart';
import '../screens/public/widgets/official_social_links.dart';

/// Modern curved and notched floating dock Bottom Navigation Bar for the Public Landing Page.
///
/// Features:
/// - Curved `BottomAppBar` with `CircularNotchedRectangle` cutout.
/// - `notchMargin: 8.0` for clean FAB clearance.
/// - White background (`Colors.white`) with 24px rounded top corners.
/// - Elevation with ambient soft shadow (`BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 20, offset: Offset(0, -4))`).
/// - 4 Navigation Items split evenly around center notch:
///   * Left: Home, Programs
///   * Right: Mudarris / Faculty, Profile / Portal
/// - Active color: Brand Forest Green (`Color(0xFF1D4314)`), Inactive: Muted slate grey (`Color(0xFF8E9BAE)`).
/// - Dynamic Profile Tab:
///   * Dynamically displays circular user avatar (~27px) when authenticated (Admin, Mudarris, Student) with a valid custom photoUrl.
///   * Logged-in photo: 2px Forest Green (`0xFF1D4314`) circular border around `ClipOval` + `NetworkImage`.
///   * Guest / no custom photoUrl / load error: Clean circular default user silhouette avatar (~27px) with 1.8px Forest Green (`0xFF1D4314`) ring, soft gradient fill, and crisp white user silhouette (`Icons.person_rounded`).
///   * Centered label "Profile" below avatar, perfectly aligned with the rest of navigation.
///   * Smooth fade-in transition & micro-loader while downloading.
/// - Direct role-based navigation or login on Profile tap.
class PublicCurvedBottomNavBar extends StatelessWidget {
  /// Current active tab index (0: Home, 1: Programs, 2: Mudarris, 3: Profile).
  final int currentIndex;

  /// Callback when a navigation tab is selected.
  final ValueChanged<int> onTabSelected;

  /// Optional callback override for Profile / Portal tap. Defaults to pushing dashboard/login.
  final VoidCallback? onProfileTap;

  /// Optional explicit avatar URL override. If omitted, dynamically resolved via AuthProvider / FirebaseAuth / Firestore.
  final String? avatarUrl;

  const PublicCurvedBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    this.onProfileTap,
    this.avatarUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BottomAppBar(
          shape: const CircularNotchedRectangle(),
          notchMargin: 8.0,
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 12.0,
          shadowColor: Colors.black.withValues(alpha: 0.08),
          padding: EdgeInsets.zero,
          height: 68.0 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.25),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                // Left Side Items (Home, Programs)
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildNavItem(
                        context: context,
                        index: 0,
                        label: 'Home',
                        inactiveIcon: Icons.home_outlined,
                        activeIcon: Icons.home_rounded,
                      ),
                      _buildNavItem(
                        context: context,
                        index: 1,
                        label: 'Events',
                        inactiveIcon: Icons.event_outlined,
                        activeIcon: Icons.event_rounded,
                      ),
                    ],
                  ),
                ),

                // Center Notch Clearance for Docked FAB
                const SizedBox(width: 64),

                // Right Side Items (Mudarris / Faculty, Profile / Portal)
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildNavItem(
                        context: context,
                        index: 2,
                        label: 'Mudarris',
                        inactiveIcon: Icons.people_outline_rounded,
                        activeIcon: Icons.people_rounded,
                      ),
                      _buildNavItem(
                        context: context,
                        index: 3,
                        label: 'Profile',
                        inactiveIcon: Icons.person_outline_rounded,
                        activeIcon: Icons.person_rounded,
                        isActionTab: true,
                        useProfileAvatar: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required int index,
    required String label,
    required IconData inactiveIcon,
    required IconData activeIcon,
    bool isActionTab = false,
    bool useProfileAvatar = false,
  }) {
    final bool isSelected = currentIndex == index;
    const selectedColor = Color(0xFF1D4314);
    const unselectedColor = Color(0xFF8E9BAE);
    final color = isSelected ? selectedColor : unselectedColor;

    Widget iconWidget;
    if (useProfileAvatar) {
      iconWidget = _ProfileTabAvatar(
        isSelected: isSelected,
        overrideAvatarUrl: avatarUrl,
        selectedColor: selectedColor,
        unselectedColor: unselectedColor,
      );
    } else {
      iconWidget = Icon(
        isSelected ? activeIcon : inactiveIcon,
        color: color,
        size: 22,
      );
    }

    return Expanded(
      child: InkWell(
        onTap: () {
          if (isActionTab || index == 3) {
            if (onProfileTap != null) {
              onProfileTap!();
            } else {
              _handleDefaultProfileTap(context);
            }
          } else {
            onTabSelected(index);
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 27,
                width: 27,
                child: Center(child: iconWidget),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: color,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleDefaultProfileTap(BuildContext context) {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.currentUser;
      if (user != null) {
        if (user.isAdmin) {
          Navigator.pushNamed(context, AppRoutes.adminDashboard);
          return;
        } else if (user.isTeacher) {
          Navigator.pushNamed(context, AppRoutes.teacherDashboard);
          return;
        } else if (user.isStudent) {
          Navigator.pushNamed(context, AppRoutes.studentDashboard);
          return;
        }
      }
    } catch (_) {}
    Navigator.pushNamed(context, AppRoutes.login);
  }
}

/// Dynamic Profile Avatar Tab Widget.
///
/// Behavior:
/// 1. Detects authenticated user via AuthProvider and/or FirebaseAuth.
/// 2. Resolves custom photoUrl from AppUser, StudentModel, FirebaseAuth photoURL, or Firestore (users, teachers, students, faculty collections).
/// 3. If authenticated & valid custom photoUrl found:
///    - Renders circular avatar (diameter 27px) using ClipOval + NetworkImage.
///    - 2px brand Forest Green (0xFF1D4314) circular border around the photo.
///    - Smooth fade-in transition, micro-loader while downloading, and errorBuilder fallback to default silhouette avatar.
/// 4. If unauthenticated (guest), no custom photoUrl, or network error loading image:
///    - Renders a clean circular default user avatar icon (diameter 27px) with a Forest Green ring border,
///      soft gradient fill, and crisp white user silhouette.
class _ProfileTabAvatar extends StatefulWidget {
  final bool isSelected;
  final String? overrideAvatarUrl;
  final Color selectedColor;
  final Color unselectedColor;

  const _ProfileTabAvatar({
    required this.isSelected,
    this.overrideAvatarUrl,
    required this.selectedColor,
    required this.unselectedColor,
  });

  @override
  State<_ProfileTabAvatar> createState() => _ProfileTabAvatarState();
}

class _ProfileTabAvatarState extends State<_ProfileTabAvatar> {
  static final Map<String, String?> _avatarCache = {};
  String? _firestoreFetchedUrl;
  String? _fetchedForUid;
  bool _isFetchingFirestore = false;

  static const double _avatarSize = 27.0;
  static const Color _brandGreen = Color(0xFF1D4314);

  @override
  Widget build(BuildContext context) {
    // 1. AuthProvider & FirebaseAuth detection
    AuthProvider? authProvider;
    try {
      authProvider = Provider.of<AuthProvider>(context, listen: true);
    } catch (_) {}

    final appUser = authProvider?.currentUser;
    User? fbUser;
    try {
      fbUser = FirebaseAuth.instance.currentUser;
    } catch (_) {}
    final bool isAuthenticated =
        (authProvider?.isAuthenticated == true && appUser != null) || fbUser != null;

    // 2. Guest / logged-out state always shows the clean default silhouette avatar
    if (!isAuthenticated) {
      return _buildDefaultAvatar();
    }

    // 3. Resolve custom photoUrl from override or in-memory user objects
    String? candidateUrl;
    if (widget.overrideAvatarUrl != null && widget.overrideAvatarUrl!.trim().isNotEmpty) {
      candidateUrl = widget.overrideAvatarUrl!.trim();
    } else if (appUser?.photoUrl != null && appUser!.photoUrl!.trim().isNotEmpty) {
      candidateUrl = appUser.photoUrl!.trim();
    } else if (appUser?.studentProfile?.photoUrl != null &&
        appUser!.studentProfile!.photoUrl.trim().isNotEmpty) {
      candidateUrl = appUser.studentProfile!.photoUrl.trim();
    } else if (fbUser?.photoURL != null && fbUser!.photoURL!.trim().isNotEmpty) {
      candidateUrl = fbUser.photoURL!.trim();
    }

    final uid = appUser?.uid ?? fbUser?.uid ?? '';
    final email = appUser?.email ?? fbUser?.email ?? '';

    // Check memory cache
    if ((candidateUrl == null || candidateUrl.isEmpty) &&
        uid.isNotEmpty &&
        _avatarCache.containsKey(uid)) {
      candidateUrl = _avatarCache[uid];
    }

    // Check previously fetched Firestore URL for this uid
    if ((candidateUrl == null || candidateUrl.isEmpty) &&
        uid.isNotEmpty &&
        _fetchedForUid == uid &&
        _firestoreFetchedUrl != null &&
        _firestoreFetchedUrl!.isNotEmpty) {
      candidateUrl = _firestoreFetchedUrl;
    }

    // 4. If authenticated but still no candidateUrl, fetch from Firestore in background
    if ((candidateUrl == null || candidateUrl.isEmpty) &&
        uid.isNotEmpty &&
        !_isFetchingFirestore &&
        _fetchedForUid != uid) {
      _fetchAvatarFromFirestore(uid, email, appUser?.role);
    }

    // 5. If authenticated user has no custom photoUrl, fall back to the default silhouette avatar
    if (candidateUrl == null || candidateUrl.isEmpty) {
      return _buildDefaultAvatar();
    }

    return _buildCircularAvatar(candidateUrl);
  }

  Future<void> _fetchAvatarFromFirestore(String uid, String email, String? role) async {
    if (_isFetchingFirestore) return;
    _isFetchingFirestore = true;

    try {
      FirebaseFirestore? firestore;
      try {
        firestore = FirebaseFirestore.instance;
      } catch (_) {}
      if (firestore == null) return;

      String? foundUrl;

      // 1. Check users collection (for Admin, Teacher, or Student)
      try {
        final doc = await firestore.collection('users').doc(uid).get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          final u = (data['photoUrl'] ?? data['avatarUrl'] ?? data['photoURL'] ?? data['avatarURL'])?.toString();
          if (u != null && u.trim().isNotEmpty) {
            foundUrl = u.trim();
          }
        }
      } catch (_) {}

      // 2. Check teachers collection ONLY for non-student / non-anonymous users
      final bool isStudentSession = (role == 'student') ||
          (FirebaseAuth.instance.currentUser?.isAnonymous ?? false);
      if (!isStudentSession && (foundUrl == null || foundUrl.isEmpty)) {
        try {
          final tDoc = await firestore.collection('teachers').doc(uid).get();
          if (tDoc.exists && tDoc.data() != null) {
            final data = tDoc.data()!;
            final u = (data['photoUrl'] ?? data['avatarUrl'] ?? data['photoURL'] ?? data['avatarURL'])?.toString();
            if (u != null && u.trim().isNotEmpty) {
              foundUrl = u.trim();
            }
          }
        } catch (_) {}
      }

      if (!isStudentSession && (foundUrl == null || foundUrl.isEmpty)) {
        try {
          final q = await firestore
              .collection('teachers')
              .where('authUid', isEqualTo: uid)
              .limit(1)
              .get();
          if (q.docs.isNotEmpty) {
            final data = q.docs.first.data();
            final u = (data['photoUrl'] ?? data['avatarUrl'] ?? data['photoURL'] ?? data['avatarURL'])?.toString();
            if (u != null && u.trim().isNotEmpty) {
              foundUrl = u.trim();
            }
          }
        } catch (_) {}
      }

      if (!isStudentSession && (foundUrl == null || foundUrl.isEmpty) && email.isNotEmpty) {
        try {
          final q = await firestore
              .collection('teachers')
              .where('email', isEqualTo: email.trim().toLowerCase())
              .limit(1)
              .get();
          if (q.docs.isNotEmpty) {
            final data = q.docs.first.data();
            final u = (data['photoUrl'] ?? data['avatarUrl'] ?? data['photoURL'] ?? data['avatarURL'])?.toString();
            if (u != null && u.trim().isNotEmpty) {
              foundUrl = u.trim();
            }
          }
        } catch (_) {}
      }

      // 3. Check students collection (by doc id or authUid)
      if (foundUrl == null || foundUrl.isEmpty) {
        try {
          final sDoc = await firestore.collection('students').doc(uid).get();
          if (sDoc.exists && sDoc.data() != null) {
            final data = sDoc.data()!;
            final u = (data['photoUrl'] ?? data['avatarUrl'] ?? data['photoURL'] ?? data['avatarURL'])?.toString();
            if (u != null && u.trim().isNotEmpty) {
              foundUrl = u.trim();
            }
          }
        } catch (_) {}
      }

      if (foundUrl == null || foundUrl.isEmpty) {
        try {
          final q = await firestore
              .collection('students')
              .where('authUid', isEqualTo: uid)
              .limit(1)
              .get();
          if (q.docs.isNotEmpty) {
            final data = q.docs.first.data();
            final u = (data['photoUrl'] ?? data['avatarUrl'] ?? data['photoURL'] ?? data['avatarURL'])?.toString();
            if (u != null && u.trim().isNotEmpty) {
              foundUrl = u.trim();
            }
          }
        } catch (_) {}
      }

      // 4. Check faculty collection (by doc id or email)
      if (foundUrl == null || foundUrl.isEmpty) {
        try {
          final fDoc = await firestore.collection('faculty').doc(uid).get();
          if (fDoc.exists && fDoc.data() != null) {
            final data = fDoc.data()!;
            final u = (data['photoUrl'] ?? data['photoURL'])?.toString();
            if (u != null && u.trim().isNotEmpty) {
              foundUrl = u.trim();
            }
          }
        } catch (_) {}
      }

      if ((foundUrl == null || foundUrl.isEmpty) && email.isNotEmpty) {
        try {
          final q = await firestore
              .collection('faculty')
              .where('email', isEqualTo: email.trim().toLowerCase())
              .limit(1)
              .get();
          if (q.docs.isNotEmpty) {
            final data = q.docs.first.data();
            final u = (data['photoUrl'] ?? data['photoURL'])?.toString();
            if (u != null && u.trim().isNotEmpty) {
              foundUrl = u.trim();
            }
          }
        } catch (_) {}
      }

      _fetchedForUid = uid;
      if (mounted && foundUrl != null && foundUrl.isNotEmpty) {
        _avatarCache[uid] = foundUrl;
        setState(() {
          _firestoreFetchedUrl = foundUrl;
        });
      }
    } catch (_) {
    } finally {
      _isFetchingFirestore = false;
    }
  }

  /// Clean circular default user avatar (diameter 27px) for guests or users without a custom photoUrl.
  Widget _buildDefaultAvatar() {
    final isSelected = widget.isSelected;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: _avatarSize,
      height: _avatarSize,
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(
          color: _brandGreen,
          width: isSelected ? 2.0 : 1.6,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: _brandGreen.withValues(alpha: 0.28),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: _buildDefaultAvatarSilhouette(),
    );
  }

  /// Soft gradient circular fill with a crisp white user silhouette.
  Widget _buildDefaultAvatarSilhouette() {
    return Container(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF4B7D42),
            Color(0xFF1D4314),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.person_rounded,
        size: 16,
        color: Colors.white,
      ),
    );
  }

  Widget _buildCircularAvatar(String url) {
    final isSelected = widget.isSelected;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: _avatarSize,
      height: _avatarSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(
          color: _brandGreen,
          width: 2.0,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: _brandGreen.withValues(alpha: 0.28),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: ClipOval(
        child: Image(
          image: NetworkImage(optimizeCloudinaryUrl(url, width: 300)),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded) return child;
            return AnimatedOpacity(
              opacity: frame == null ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              child: child,
            );
          },
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              color: const Color(0xFFF1F5F9),
              child: const Center(
                child: SizedBox(
                  width: 10,
                  height: 10,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    valueColor: AlwaysStoppedAnimation<Color>(_brandGreen),
                  ),
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            return _buildDefaultAvatarSilhouette();
          },
        ),
      ),
    );
  }
}

/// Circular Floating Action Button matching the CenterDocked spec:
/// - Deep forest green gradient (`Color(0xFF1D4314)` to `Color(0xFF285C1D)`)
/// - Circular shape with subtle glow / ambient shadow
/// - White icon inside
/// - Triggers quick action bottom sheet
class PublicCurvedNavFab extends StatelessWidget {
  final VoidCallback onTap;
  final IconData icon;
  final String tooltip;

  const PublicCurvedNavFab({
    super.key,
    required this.onTap,
    this.icon = Icons.menu_book_rounded,
    this.tooltip = 'Quick Actions & Inquiries',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF285C1D),
            Color(0xFF1D4314),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D4314).withValues(alpha: 0.38),
            blurRadius: 16,
            offset: const Offset(0, 6),
            spreadRadius: 1,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Center(
              child: Icon(
                icon,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the quick actions modal sheet for admission inquiries, course overview, or contact.
void showPublicQuickActionsSheet(
  BuildContext context, {
  ValueChanged<int>? onSelectTab,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (modalContext) {
      return Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.only(top: 12, bottom: 28, left: 20, right: 20),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Top drag pill
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Sheet Header
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppTheme.mintAccent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.forestGreen.withValues(alpha: 0.15),
                      ),
                    ),
                    child: const Icon(
                      Icons.school_rounded,
                      color: Color(0xFF1D4314),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quick Services & Inquiries',
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Al Fatah Integrated Dars • Pulamanthole',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(modalContext),
                    icon: const Icon(Icons.close_rounded, size: 20, color: AppTheme.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Action 1: Admissions Inquiry
              _QuickActionCard(
                icon: Icons.app_registration_rounded,
                title: 'Admissions & Enrollment Inquiry',
                subtitle: 'Direct WhatsApp inquiry for dual-track Dars admissions',
                badgeText: 'Open',
                onTap: () {
                  Navigator.pop(modalContext);
                  PublicLinkUtils.openWhatsApp(context);
                },
              ),
              const SizedBox(height: 10),

              // Action 2: About Us
              _QuickActionCard(
                icon: Icons.info_outline_rounded,
                title: 'About Us',
                subtitle: 'Vision, mission & campus overview',
                onTap: () {
                  Navigator.pop(modalContext);
                  if (onSelectTab != null) {
                    onSelectTab(3); // About Us view
                  }
                },
              ),
              const SizedBox(height: 10),

              // Action 3: Faculty & Mudarris
              _QuickActionCard(
                icon: Icons.people_outline_rounded,
                title: 'Meet Our Mudarris Faculty',
                subtitle: 'Explore qualifications and scholarly mentorship',
                onTap: () {
                  Navigator.pop(modalContext);
                  if (onSelectTab != null) {
                    onSelectTab(2); // Mudarris tab
                  }
                },
              ),
              const SizedBox(height: 10),

              // Action 4: Campus Office & Direct Call
              _QuickActionCard(
                icon: Icons.phone_in_talk_rounded,
                title: 'Call Campus Office',
                subtitle: 'Direct phone contact & admissions assistance',
                onTap: () {
                  Navigator.pop(modalContext);
                  PublicLinkUtils.callPhone(context);
                },
              ),
              const SizedBox(height: 14),
              Text(
                'Follow Our Official Pages',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              const OfficialSocialPillBar(
                isDark: false,
                compact: true,
              ),
            ],
          ),
        ),
      ),
    );
    },
  );
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badgeText;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badgeText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAF7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(icon, color: const Color(0xFF1D4314), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (badgeText != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            badgeText!,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF1D4314),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
