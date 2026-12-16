import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../../../core/route_guard.dart';
import '../../../models/faculty_model.dart';
import '../../../models/batch_model.dart';
import '../../../models/hero_banner_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../utils/cloudinary_utils.dart';
import '../utils/public_link_utils.dart';
import 'faculty_management_dialog.dart';
import '../../admin/widgets/banner_management_dialog.dart';
import '../../../services/hero_banner_service.dart';
import 'institutional_specialities_section.dart';
import 'official_social_links.dart';
import 'public_batches_sheet.dart';
import '../student_achievements_gallery_screen.dart';
import '../../../widgets/al_fatah_header_logo_widget.dart';
import '../../../widgets/public_curved_bottom_nav_bar.dart';
import '../../../widgets/campus_events_section.dart';
import '../../../widgets/mudarris_profile_sheet.dart';
import '../../../widgets/student_achievements_section.dart';
import '../../../services/app_update_service.dart';

/// Modern Mobile App UI View inspired by premium native mobile app designs.
/// Featuring:
/// - Native App Header with Location badge & Portal Login button
/// - Interactive Search Bar with instant filtering
/// - Category Filter Chips (All, Programs, Batches, Mudarris, Contact)
/// - Featured Hero Promo Carousel with indicators
/// - "Our Services" / Quick Action Squircle Grid
/// - Mudarris / Faculty cards matching Image 2's design
/// - Active Enrollment Batches cards
/// - Dedicated Bottom Navigation Bar (Home, Programs, Mudarris, About/Contact)
class PublicMobileAppView extends StatefulWidget {
  final VoidCallback? onSwitchToWebView;
  final bool isAdminPreview;

  const PublicMobileAppView({
    super.key,
    this.onSwitchToWebView,
    this.isAdminPreview = false,
  });

  @override
  State<PublicMobileAppView> createState() => _PublicMobileAppViewState();
}

class _PublicMobileAppViewState extends State<PublicMobileAppView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  int _currentTabIndex = 0; // 0: Home, 1: Programs, 2: Mudarris, 3: About/Contact
  String _selectedCategory = 'All';
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Banner carousel controller
  final PageController _bannerController = PageController(viewportFraction: 1.0);
  int _currentBannerIndex = 0;
  Timer? _bannerTimer;

  final HeroBannerService _bannerService = HeroBannerService();
  StreamSubscription<List<HeroBannerModel>>? _heroBannersSub;
  List<HeroBannerModel> _customHeroBanners = [];

  int _heroVideoLoadSeq = 0;
  String? _activeHeroVideoUrl;
  String? _activeYouTubeId;
  bool _isDisposed = false;
  final List<VideoPlayerController> _heroControllersToDispose = [];

  // Active slide video controller for hero carousel
  VideoPlayerController? _heroVideoController;
  Timer? _heroVideoRetryTimer;

  final List<_BannerItem> _defaultBanners = [
    _BannerItem(
      badge: 'ADMISSIONS 2026-27',
      title: 'AL FATAH\nINTEGRATED DARS',
      subtitle: 'Masjidul Fatah, Pulamanthole',
      ctaText: 'Portal Login',
      gradientColors: const [Color(0xFF1D4314), Color(0xFF2E6520)],
      accentColor: const Color(0xFFD4AF37),
      icon: Icons.school_rounded,
      action: _BannerAction.login,
      videoUrl: HeroBannerService.defaultBuiltInVideoUrls[0],
    ),
    _BannerItem(
      badge: 'SCHOLARLY MENTORSHIP',
      title: 'Senior Mudarris\nFaculty Guidance',
      subtitle: 'Trained by accomplished Islamic scholars with personal moral tarbiyah.',
      ctaText: 'Meet Mudarris',
      gradientColors: const [Color(0xFF1B3B2B), Color(0xFF104A30)],
      accentColor: const Color(0xFFD4AF37),
      icon: Icons.supervised_user_circle_rounded,
      action: _BannerAction.mudarris,
      videoUrl: HeroBannerService.defaultBuiltInVideoUrls[1],
    ),
    _BannerItem(
      badge: 'OUR VISION & MISSION',
      title: 'Harmonizing Deen &\nModern Education',
      subtitle: 'Nurturing morally grounded scholars with academic excellence at Masjidul Fatah, Pulamanthole.',
      ctaText: 'Our Vision',
      gradientColors: const [Color(0xFF1D4314), Color(0xFF143518)],
      accentColor: const Color(0xFFD4AF37),
      icon: Icons.lightbulb_outline_rounded,
      action: _BannerAction.vision,
      videoUrl: HeroBannerService.defaultBuiltInVideoUrls[2],
    ),
  ];

  List<_BannerItem> get _banners {
    if (_customHeroBanners.isEmpty) return _defaultBanners;
    return _customHeroBanners.map((b) {
      return _BannerItem(
        badge: b.badge.isNotEmpty ? b.badge : 'AL FATAH DARS',
        title: b.title.isNotEmpty ? b.title : 'AL FATAH\nINTEGRATED DARS',
        subtitle: b.subtitle,
        ctaText: b.isYouTube ? 'Watch Video' : 'Portal Login',
        gradientColors: const [Color(0xFF1D4314), Color(0xFF2E6520)],
        accentColor: const Color(0xFFD4AF37),
        icon: Icons.school_rounded,
        action: b.isYouTube ? _BannerAction.externalVideo : _BannerAction.login,
        videoUrl: b.videoUrl,
      );
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _startBannerAutoSlide();
    _loadActiveSlideVideo(0);
    _heroBannersSub = _bannerService.streamBanners(activeOnly: true).listen(
      (banners) {
        if (_isDisposed || !mounted) return;
        setState(() {
          _customHeroBanners = banners;
          if (_currentBannerIndex >= _banners.length) {
            _currentBannerIndex = 0;
          }
        });
        _startBannerAutoSlide();
        _loadActiveSlideVideo(_currentBannerIndex);
      },
      onError: (_) {},
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateService.checkForUpdateIfNeeded(context);
      }
    });
  }

  /// Loads only the active slide video cleanly with muted looping (`setVolume(0)`, `setLooping(true)`).
  Future<void> _loadActiveSlideVideo(int slideIndex) async {
    if (_isDisposed || !mounted) return;
    final slides = _banners;
    if (slides.isEmpty) return;

    final safeIndex = slideIndex % slides.length;
    final targetUrl = slides[safeIndex].videoUrl.trim();
    if (targetUrl.isEmpty) return;

    _heroVideoRetryTimer?.cancel();

    final alreadyActive = targetUrl == _activeHeroVideoUrl &&
        ((_heroVideoController != null &&
                _heroVideoController!.value.isInitialized) ||
            _activeYouTubeId != null);
    if (alreadyActive) return;

    final reqSeq = ++_heroVideoLoadSeq;
    final ytId = HeroBannerModel.extractYouTubeId(targetUrl);
    if (ytId != null) {
      final oldController = _heroVideoController;
      setState(() {
        _activeHeroVideoUrl = targetUrl;
        _activeYouTubeId = ytId;
        _heroVideoController = null;
      });
      if (oldController != null) {
        _safeDisposeHeroController(oldController);
      }
      return;
    }

    final videoController = VideoPlayerController.networkUrl(
      Uri.parse(targetUrl),
    );

    try {
      await videoController.initialize();
      if (_isDisposed || !mounted || reqSeq != _heroVideoLoadSeq) {
        videoController.dispose();
        return;
      }

      // REQUIRED: Must be muted and looped cleanly for Web & Android carousel slides
      await videoController.setVolume(0.0);
      await videoController.setLooping(true);
      await videoController.play();

      if (_isDisposed || !mounted || reqSeq != _heroVideoLoadSeq) {
        videoController.dispose();
        return;
      }

      final oldController = _heroVideoController;
      setState(() {
        _activeHeroVideoUrl = targetUrl;
        _activeYouTubeId = null;
        _heroVideoController = videoController;
      });

      if (oldController != null) {
        _safeDisposeHeroController(oldController);
      }
    } catch (error) {
      try {
        videoController.dispose();
      } catch (_) {}
      if (kDebugMode) {
        debugPrint('Hero Video initialization error ($targetUrl): $error');
      }
      if (!_isDisposed && mounted && reqSeq == _heroVideoLoadSeq && slides.length > 1) {
        _heroVideoRetryTimer?.cancel();
        _heroVideoRetryTimer = Timer(const Duration(seconds: 2), () {
          if (!_isDisposed && mounted && reqSeq == _heroVideoLoadSeq) {
            final nextIdx = (_currentBannerIndex + 1) % slides.length;
            if (_bannerController.hasClients) {
              _bannerController.animateToPage(
                nextIdx,
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeInOutCubic,
              );
            } else {
              _loadActiveSlideVideo(nextIdx);
            }
          }
        });
      }
    }
  }

  void _safeDisposeHeroController(VideoPlayerController oldController) {
    _heroControllersToDispose.add(oldController);
    Future.delayed(const Duration(milliseconds: 900), () {
      if (_heroControllersToDispose.contains(oldController)) {
        _heroControllersToDispose.remove(oldController);
        try {
          oldController.dispose();
        } catch (_) {}
      }
    });
  }

  void _startBannerAutoSlide() {
    _bannerTimer?.cancel();
    if (_banners.length <= 1) return;
    _bannerTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
      final slideCount = _banners.length;
      if (slideCount > 1 && _bannerController.hasClients) {
        final nextIndex = (_currentBannerIndex + 1) % slideCount;
        _bannerController.animateToPage(
          nextIndex,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _heroBannersSub?.cancel();
    _bannerTimer?.cancel();
    _heroVideoRetryTimer?.cancel();
    _bannerController.dispose();
    _searchController.dispose();
    _heroVideoController?.dispose();
    _heroVideoController = null;
    for (final c in _heroControllersToDispose) {
      try {
        c.dispose();
      } catch (_) {}
    }
    _heroControllersToDispose.clear();
    super.dispose();
  }

  void _navigateToLogin() {
    Navigator.pushNamed(context, AppRoutes.login);
  }

  void _openAchievementsGallery() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const StudentAchievementsGalleryScreen(),
      ),
    );
  }

  bool get _isAdmin {
    if (widget.isAdminPreview) return true;
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      return authProvider.currentUser?.isAdmin ?? false;
    } catch (_) {
      return false;
    }
  }

  bool get _isTeacher {
    if (_isAdmin) return false;
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      return authProvider.currentUser?.isTeacher ?? false;
    } catch (_) {
      return false;
    }
  }

  bool get _isStudent {
    if (_isAdmin || _isTeacher) return false;
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      return authProvider.currentUser?.isStudent ?? false;
    } catch (_) {
      return false;
    }
  }

  void _navigateBackToAdmin() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.adminDashboard, (route) => false);
    }
  }

  void _navigateBackToTeacher() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.teacherDashboard, (route) => false);
    }
  }

  void _navigateBackToStudent() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.studentDashboard, (route) => false);
    }
  }

  void _handleProfileNavigation() {
    if (_isAdmin) {
      _navigateBackToAdmin();
      return;
    }
    if (_isTeacher) {
      _navigateBackToTeacher();
      return;
    }
    if (_isStudent) {
      _navigateBackToStudent();
      return;
    }
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.currentUser;
      if (user != null) {
        if (user.isAdmin) {
          _navigateBackToAdmin();
        } else if (user.isTeacher) {
          _navigateBackToTeacher();
        } else if (user.isStudent) {
          _navigateBackToStudent();
        } else {
          _navigateToLogin();
        }
        return;
      }
    } catch (_) {}
    _navigateToLogin();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      // Sleek Top App Bar
      appBar: _buildMobileAppBar(),
      body: Column(
        children: [
          // Admin Preview Mode Notice Banner
          if (_isAdmin)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              color: const Color(0xFF1D4314),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.admin_panel_settings_rounded, size: 14, color: Colors.white),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Admin Preview Mode • Return to Dashboard',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: _navigateBackToAdmin,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(Icons.arrow_forward_rounded, size: 12, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _currentTabIndex,
              children: [
                _buildHomeDashboardTab(),
                _buildProgramsTab(),
                _buildMudarrisTab(),
                _buildAboutContactTab(),
              ],
            ),
          ),
        ],
      ),
      // Center Floating Action Button (FAB)
      floatingActionButton: PublicCurvedNavFab(
        onTap: () => showPublicQuickActionsSheet(
          context,
          onSelectTab: (index) => setState(() => _currentTabIndex = index),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      // Modern Curved & Notched Bottom Navigation Bar
      bottomNavigationBar: Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          final user = authProvider.currentUser;
          final dynamicAvatar = user?.photoUrl ?? user?.studentProfile?.photoUrl;
          return PublicCurvedBottomNavBar(
            currentIndex: _currentTabIndex,
            onTabSelected: (index) => setState(() => _currentTabIndex = index),
            onProfileTap: _handleProfileNavigation,
            avatarUrl: dynamicAvatar,
          );
        },
      ),
    );
  }

  // ==================== APP BAR ====================
  PreferredSizeWidget _buildMobileAppBar() {
    final isAdmin = _isAdmin;
    final isTeacher = _isTeacher;
    final isStudent = _isStudent;
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 400;
    final isVeryCompact = screenWidth < 395;

    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      toolbarHeight: 64,
      automaticallyImplyLeading: false,
      titleSpacing: isVeryCompact ? 10 : (isCompact ? 12 : 16),
      centerTitle: false,
      title: AlFatahHeaderLogoWidget(
        logoSize: isVeryCompact ? 34.0 : (isCompact ? 38.0 : 42.0),
        showBadge: !isVeryCompact,
      ),
      actions: [
        if (isAdmin)
          IconButton(
            onPressed: () => FacultyManagementDialog.show(context),
            tooltip: 'Manage Faculty',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            icon: const Icon(Icons.edit_note_rounded, color: AppTheme.forestGreen, size: 20),
          ),
        // Portal Login Pill Button or Back to Admin / Teacher / Student Portal Button
        Padding(
          padding: EdgeInsets.only(right: isVeryCompact ? 10 : 12, left: 2),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: isAdmin
                  ? _navigateBackToAdmin
                  : (isTeacher
                      ? _navigateBackToTeacher
                      : (isStudent ? _navigateBackToStudent : _navigateToLogin)),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isVeryCompact ? 9 : (isCompact ? 10 : 11),
                  vertical: 5.5,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1D4314), Color(0xFF2B5F1F)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.forestGreen.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isAdmin
                          ? Icons.admin_panel_settings_rounded
                          : (isTeacher
                              ? Icons.dashboard_rounded
                              : (isStudent ? Icons.school_rounded : Icons.lock_outline_rounded)),
                      color: Colors.white,
                      size: 13,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isAdmin
                          ? (screenWidth < 350 ? 'Admin' : 'Back to Admin')
                          : (isTeacher
                              ? (isCompact ? 'Portal' : 'Back to Teacher Portal')
                              : (isStudent
                                  ? (isCompact ? 'Portal' : 'Back to Student')
                                  : 'Portal Login')),
                      style: GoogleFonts.inter(
                        fontSize: isCompact ? 10.5 : 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          color: AppTheme.borderLight,
          height: 1,
        ),
      ),
    );
  }

  // ==================== TAB 0: HOME DASHBOARD ====================
  Widget _buildHomeDashboardTab() {
    return RefreshIndicator(
      onRefresh: () async {
        setState(() {});
      },
      color: AppTheme.forestGreen,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 14),

            // 1. Search Bar
            _buildSearchBar(),

            const SizedBox(height: 14),

            // 2. Horizontal Category Filter Chips
            _buildCategoryChips(),

            const SizedBox(height: 16),

            // 3. Featured Promo / Carousel Banner
            _buildPromoCarousel(),

            const SizedBox(height: 22),

            // 4. "Our Services" / Quick Action Grid
            _buildQuickServicesSection(),

            const SizedBox(height: 24),

            // 4.5. Campus Events & Fest Carousel (Latest 3 + View All -> Programs Tab)
            CampusEventsSection(
              limit: 3,
              onViewAllTap: () => setState(() => _currentTabIndex = 1),
            ),

            // 4.7. Student Achievements Showcase Carousel (auto-hidden when empty)
            StudentAchievementsSection(
              searchQuery: _searchQuery,
              sectionMargin: const EdgeInsets.only(top: 24),
            ),

            const SizedBox(height: 24),

            // 5. Featured Mudarris / Faculty Section
            _buildFacultySection(),

            const SizedBox(height: 24),

            // 6. Active Batches & Curricula Section
            _buildBatchesSection(),

            const SizedBox(height: 24),

            // 7. Campus & Mission Card
            _buildMissionCard(),

            const SizedBox(height: 24),

            // 7.5. Institutional Specialities Highlight Section
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: InstitutionalSpecialitiesSection(compact: true),
            ),

            const SizedBox(height: 24),

            // 8. Quick Contact Action Bar
            _buildQuickContactBar(),
          ],
        ),
      ),
    );
  }

  // ==================== SEARCH BAR ====================
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            const Icon(Icons.search_rounded, color: AppTheme.textMuted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val.trim();
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search programs, mudarris, kitabs...',
                  hintStyle: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppTheme.textMuted,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 16, color: AppTheme.textMuted),
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                  });
                },
              ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 8),
              width: 1,
              height: 24,
              color: AppTheme.borderLight,
            ),
            IconButton(
              icon: const Icon(Icons.tune_rounded, size: 18, color: AppTheme.forestGreen),
              tooltip: 'Filter Categories',
              onPressed: () => _showFilterSheet(),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== CATEGORY FILTER CHIPS ====================
  Widget _buildCategoryChips() {
    final categories = ['All', 'Events', 'Achievements', 'Mudarris', 'Admissions', 'Contact'];

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = _selectedCategory == cat;

          return InkWell(
            onTap: () {
              setState(() {
                _selectedCategory = cat;
              });
              if (cat == 'Events') {
                setState(() => _currentTabIndex = 1);
              } else if (cat == 'Achievements') {
                _openAchievementsGallery();
              } else if (cat == 'Mudarris') {
                setState(() => _currentTabIndex = 2);
              } else if (cat == 'Contact') {
                setState(() => _currentTabIndex = 3);
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? AppTheme.forestGreen : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? AppTheme.forestGreen : AppTheme.borderLight,
                  width: 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppTheme.forestGreen.withValues(alpha: 0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Text(
                  cat,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? Colors.white : AppTheme.textSecondary,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ==================== PROMO CAROUSEL ====================
  Widget _buildPromoCarousel() {
    final slides = _banners;
    final safeIndex = slides.isEmpty
        ? 0
        : _currentBannerIndex.clamp(0, slides.length - 1);
    final controller = _heroVideoController;
    final bool isVideoReady = controller != null && controller.value.isInitialized;

    final media = MediaQuery.of(context);
    final isNarrowBanner = media.size.width < 390;
    final textScale = media.textScaler.scale(1.0).clamp(1.0, 1.35);
    final bannerHeight = (isNarrowBanner ? 204.0 : 190.0) * textScale;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Container(
            height: bannerHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F260A).withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // ==================== LAYER 1 (BASE): ACTIVE SLIDE VIDEO ====================
                  Positioned.fill(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 600),
                      switchInCurve: Curves.easeIn,
                      switchOutCurve: Curves.easeOut,
                      child: _activeYouTubeId != null
                          ? Image.network(
                              'https://img.youtube.com/vi/$_activeYouTubeId/hqdefault.jpg',
                              key: ValueKey<String>('mob_yt_${_activeYouTubeId!}'),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const _VideoShimmerPlaceholder(
                                key: ValueKey<String>('shimmer_yt'),
                              ),
                            )
                          : (isVideoReady
                              ? SizedBox.expand(
                                  key: ObjectKey(controller),
                                  child: FittedBox(
                                    fit: BoxFit.cover,
                                    child: SizedBox(
                                      width: controller.value.size.width,
                                      height: controller.value.size.height,
                                      child: VideoPlayer(controller),
                                    ),
                                  ),
                                )
                              : const _VideoShimmerPlaceholder(
                                  key: ValueKey<String>('shimmer'),
                                )),
                    ),
                  ),

                  // ==================== LAYER 2 (OVERLAY): SEMI-TRANSPARENT GREEN GRADIENT ====================
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            const Color(0xFF1D4314).withValues(alpha: 0.82),
                            const Color(0xFF0F260A).withValues(alpha: 0.72),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ==================== LAYER 3 (CAROUSEL SLIDER): PAGEVIEW ON TOP ====================
                  PageView.builder(
                    controller: _bannerController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: slides.length,
                    onPageChanged: (index) {
                      setState(() => _currentBannerIndex = index);
                      _loadActiveSlideVideo(index);
                    },
                    itemBuilder: (context, index) {
                      final item = slides[index];
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: item.action == _BannerAction.vision
                            ? () => _handleBannerAction(item.action, item.videoUrl)
                            : null,
                        child: Container(
                          color: Colors.transparent, // Completely transparent so shared video shows through seamlessly
                          padding: const EdgeInsets.all(18),
                          child: Stack(
                          children: [
                            // Decorative watermark icon
                            Positioned(
                              right: -10,
                              bottom: -15,
                              child: Icon(
                                item.icon,
                                size: 110,
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.25),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Text(
                                        item.badge,
                                        style: GoogleFonts.inter(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                          color: item.accentColor,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                        height: 1.15,
                                      ),
                                    ),
                                    if (item.subtitle.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        item.subtitle,
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: Colors.white.withValues(alpha: 0.90),
                                          height: 1.3,
                                        ),
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                                Row(
                                  children: [
                                    InkWell(
                                      onTap: () => _handleBannerAction(
                                        item.action,
                                        item.videoUrl,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              item.ctaText,
                                              style: GoogleFonts.inter(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.forestGreen,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 13,
                                              color: AppTheme.forestGreen,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                    },
                  ),

                  // Admin quick Banner Manager trigger on mobile preview
                  if (_isAdmin)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: InkWell(
                        onTap: () => BannerManagementDialog.show(context),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.video_collection_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Banners',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (slides.length > 1) ...[
            const SizedBox(height: 8),
            // Carousel Dots Indicator
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(slides.length, (index) {
                final isActive = safeIndex == index;
                return GestureDetector(
                  onTap: () {
                    _bannerController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeInOutCubic,
                    );
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: isActive ? 20 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isActive ? AppTheme.forestGreen : AppTheme.borderLight,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }

  // ==================== "OUR SERVICES" / QUICK ACTION GRID ====================
  Widget _buildQuickServicesSection() {
    final actions = [
      _QuickAction(
        title: 'Portal Login',
        subtitle: 'Access',
        icon: Icons.vpn_key_rounded,
        bgColor: const Color(0xFFE8F5E9),
        iconColor: const Color(0xFF2E7D32),
        onTap: _navigateToLogin,
      ),
      _QuickAction(
        title: 'Events',
        subtitle: 'Campus & Fest',
        icon: Icons.event_rounded,
        bgColor: const Color(0xFFE3F2FD),
        iconColor: const Color(0xFF1565C0),
        onTap: () => setState(() => _currentTabIndex = 1),
      ),
      _QuickAction(
        title: 'Achievements',
        subtitle: 'Student Awards',
        icon: Icons.emoji_events_outlined,
        bgColor: const Color(0xFFFFF8E1),
        iconColor: const Color(0xFFF57F17),
        onTap: _openAchievementsGallery,
      ),
      _QuickAction(
        title: 'Mudarris',
        subtitle: 'Scholars',
        icon: Icons.supervised_user_circle_rounded,
        bgColor: const Color(0xFFFFF3E0),
        iconColor: const Color(0xFFE65100),
        onTap: () => setState(() => _currentTabIndex = 2),
      ),
      _QuickAction(
        title: 'Call Us',
        subtitle: '+91 90612...',
        icon: Icons.phone_in_talk_rounded,
        bgColor: const Color(0xFFF3E5F5),
        iconColor: const Color(0xFF7B1FA2),
        onTap: () => PublicLinkUtils.callPhone(context),
      ),
      _QuickAction(
        title: 'WhatsApp',
        subtitle: 'Quick Chat',
        icon: Icons.chat_rounded,
        bgColor: const Color(0xFFE0F2F1),
        iconColor: const Color(0xFF00796B),
        onTap: () => PublicLinkUtils.openWhatsApp(context),
      ),
      _QuickAction(
        title: 'Location',
        subtitle: 'Google Map',
        icon: Icons.map_rounded,
        bgColor: const Color(0xFFFFEBEE),
        iconColor: const Color(0xFFC62828),
        onTap: () => PublicLinkUtils.openMap(context),
      ),
      _QuickAction(
        title: 'About Us',
        subtitle: 'Vision & Info',
        icon: Icons.info_outline_rounded,
        bgColor: const Color(0xFFECEFF1),
        iconColor: const Color(0xFF455A64),
        onTap: () => setState(() => _currentTabIndex = 3),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Our Services',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, gridConstraints) {
              final isNarrowGrid = gridConstraints.maxWidth < 360;
              final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3);
              final boxSize = isNarrowGrid ? 48.0 : 54.0;
              final tileHeight = boxSize + (42.0 * textScale);

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: actions.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 10,
                  mainAxisExtent: tileHeight,
                ),
                itemBuilder: (context, index) {
                  final a = actions[index];
                  return Align(
                    alignment: Alignment.topCenter,
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        onTap: a.onTap,
                        borderRadius: BorderRadius.circular(14),
                        hoverColor: Colors.transparent,
                        focusColor: Colors.transparent,
                        highlightColor: a.iconColor.withValues(alpha: 0.06),
                        splashColor: a.iconColor.withValues(alpha: 0.14),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: boxSize,
                                height: boxSize,
                                decoration: BoxDecoration(
                                  color: a.bgColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: a.iconColor.withValues(alpha: 0.15),
                                    width: 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.02),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Icon(a.icon, color: a.iconColor, size: isNarrowGrid ? 22 : 24),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                a.title,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                a.subtitle,
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  color: AppTheme.textMuted,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  // ==================== MUDARRIS / FACULTY SHOWCASE (LIKE IMAGE 2) ====================
  Widget _buildFacultySection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Esteemed Mudarris',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.mintAccent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'FACULTY',
                        style: GoogleFonts.inter(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.forestGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => setState(() => _currentTabIndex = 2),
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    children: [
                      Text(
                        'See All',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.forestGreen,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 16, color: AppTheme.forestGreen),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Stream real active Mudarris profiles from Firestore
          _buildLiveFacultyStream(
            limit: 3,
            emptySearchMessage: 'No Mudarris matching your search.',
          ),
        ],
      ),
    );
  }

  Widget _buildLiveFacultyStream({
    int? limit,
    required String emptySearchMessage,
  }) {
    return StreamBuilder<QuerySnapshot>(
      stream: _getFacultyStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.forestGreen),
              ),
            ),
          );
        }

        List<FacultyModel> facultyList = [];
        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          facultyList = snapshot.data!.docs
              .map((doc) => FacultyModel.fromMap(
                    doc.data() as Map<String, dynamic>,
                    doc.id,
                  ))
              .where((f) => f.isActive)
              .toList();
          facultyList.sort((a, b) => a.order.compareTo(b.order));
        }

        if (facultyList.isEmpty) {
          return _searchQuery.isNotEmpty
              ? _buildNoResultsNotice(emptySearchMessage)
              : _buildEmptyFacultyNotice();
        }

        if (_searchQuery.isNotEmpty) {
          final q = _searchQuery.toLowerCase();
          facultyList = facultyList
              .where((f) =>
                  f.name.toLowerCase().contains(q) ||
                  f.designation.toLowerCase().contains(q) ||
                  f.specialization.toLowerCase().contains(q))
              .toList();
        }

        final displayList =
            limit != null ? facultyList.take(limit).toList() : facultyList;

        if (displayList.isEmpty) {
          return _buildNoResultsNotice(emptySearchMessage);
        }

        return Column(
          children: displayList.map((f) => _buildFacultyCard(f)).toList(),
        );
      },
    );
  }

  Widget _buildEmptyFacultyNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: const BoxDecoration(
              color: AppTheme.mintAccent,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.school_outlined,
              size: 26,
              color: AppTheme.forestGreen,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Faculty profiles will be updated soon',
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Mudarris profiles added by the administration will appear here.',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // Mudarris Card styled like Image 2
  Widget _buildFacultyCard(FacultyModel faculty) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => MudarrisProfileSheet.show(context, faculty: faculty),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppTheme.softBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: faculty.photoUrl != null && faculty.photoUrl!.isNotEmpty
                  ? Image.network(
                      optimizeCloudinaryUrl(faculty.photoUrl!, width: 300),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _buildAvatarFallback(faculty.name),
                    )
                  : _buildAvatarFallback(faculty.name),
            ),
          ),
          const SizedBox(width: 12),
          // Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        faculty.name,
                        style: GoogleFonts.outfit(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Rating / Senior Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 12, color: Color(0xFFF57F17)),
                          const SizedBox(width: 2),
                          Text(
                            'Senior',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFF57F17),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  faculty.designation,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.forestGreen,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  faculty.specialization.isNotEmpty
                      ? faculty.specialization
                      : faculty.qualification,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.mintAccent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Dars Mudarris',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.forestGreen,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      children: [
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.phone_outlined, size: 18, color: AppTheme.forestGreen),
                          onPressed: () => PublicLinkUtils.callPhone(context, faculty.phone),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Color(0xFF25D366)),
                          onPressed: () => PublicLinkUtils.openWhatsApp(context, faculty.phone),
                        ),
                      ],
                    ),
                  ],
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

  Widget _buildAvatarFallback(String name) {
    final initials = name
        .replaceAll('Usthad', '')
        .trim()
        .split(' ')
        .take(2)
        .map((s) => s.isNotEmpty ? s[0] : '')
        .join();

    return Container(
      color: AppTheme.mintAccent,
      child: Center(
        child: Text(
          initials.isNotEmpty ? initials.toUpperCase() : 'U',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.forestGreen,
          ),
        ),
      ),
    );
  }

  // ==================== ACTIVE BATCHES & CURRICULUM SECTION ====================
  Widget _buildBatchesSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Academic Batches',
                style: GoogleFonts.outfit(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              InkWell(
                onTap: () => PublicAcademicBatchesSheet.show(context),
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    children: [
                      Text(
                        'View All',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.forestGreen,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 16, color: AppTheme.forestGreen),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot>(
            stream: _getBatchesStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.forestGreen,
                      strokeWidth: 2,
                    ),
                  ),
                );
              }

              List<BatchModel> batches = [];
              if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                batches = snapshot.data!.docs
                    .map((doc) => BatchModel.fromMap(
                          doc.data() as Map<String, dynamic>,
                          doc.id,
                        ))
                    .where((b) {
                      final status = b.status.trim().toLowerCase();
                      return status == 'active' || status.isEmpty;
                    })
                    .toList()
                  ..sort(
                    (a, b) => a.batchName
                        .toLowerCase()
                        .compareTo(b.batchName.toLowerCase()),
                  );
              }

              if (batches.isEmpty) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.groups_outlined,
                        color: AppTheme.forestGreen,
                        size: 28,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Batch details will be updated soon',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return Column(
                children: batches.take(3).map((b) => _buildBatchCard(b)).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBatchCard(BatchModel batch) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => PublicAcademicBatchesSheet.show(
            context,
            initialBatchId: batch.batchId,
          ),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.mintAccent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.school_rounded, color: AppTheme.forestGreen, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  batch.batchName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  batch.courseName.isNotEmpty ? batch.courseName : 'Integrated Curriculum',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.softBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Text(
                batch.batchNumber.isNotEmpty ? batch.batchNumber : 'Active',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.forestGreen,
                ),
              ),
            ),
          ),
        ],
            ),
          ),
        ),
      ),
    );
  }

  // ==================== CAMPUS & MISSION CARD ====================
  Widget _buildMissionCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_stories_rounded, color: AppTheme.forestGreen, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Vision & Character Building',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              AppConstants.arabicTitle,
              style: GoogleFonts.amiri(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppTheme.forestGreen,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Al Fatah Integrated Dars seamlessly integrates classical Islamic texts with contemporary high school education, preparing students for moral leadership and academic distinction.',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppTheme.textSecondary,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== QUICK CONTACT BAR ====================
  Widget _buildQuickContactBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1D4314), Color(0xFF26521A)],
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Have Admission Questions?',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Talk directly with our administration',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => PublicLinkUtils.callPhone(context),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppTheme.forestGreen,
                      ),
                      icon: const Icon(Icons.phone_rounded, size: 18),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => PublicLinkUtils.openWhatsApp(context),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(color: Colors.white12, height: 1),
            const SizedBox(height: 12),
            Text(
              'Follow Our Official Pages',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 8),
            const OfficialSocialPillBar(
              isDark: true,
              compact: true,
            ),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 1: PROGRAMS & EVENTS ====================
  Widget _buildProgramsTab() {
    return const SingleChildScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(left: 16, right: 16, top: 18, bottom: 100),
      child: CampusEventsSection(
        padding: EdgeInsets.zero,
        verticalList: true,
        showEmptyState: true,
      ),
    );
  }

  // ==================== TAB 2: MUDARRIS / FACULTY TAB ====================
  Widget _buildMudarrisTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Esteemed Mudarris Faculty',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Scholarly mentorship grounded in authentic Islamic traditions',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          // Search in Faculty
          _buildSearchBar(),
          const SizedBox(height: 16),

          _buildLiveFacultyStream(
            emptySearchMessage: 'No Mudarris found matching your search.',
          ),
        ],
      ),
    );
  }

  // ==================== TAB 3: ABOUT & CONTACT ====================
  Widget _buildAboutContactTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Institution Header Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1D4314), Color(0xFF285C1D)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Image.asset(
                      'assets/images/logo_icon.png',
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.mosque_rounded,
                        color: AppTheme.forestGreen,
                        size: 36,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'درس الفتح للدراسات الإسلامية المتكاملة',
                  style: GoogleFonts.amiri(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'AL FATAH INTEGRATED DARS',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'Masjidul Fatah, Pulamanthole',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: Colors.white70,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Vision Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.lightbulb_outline_rounded, color: AppTheme.forestGreen, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Our Vision',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  AppConstants.vision,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          const InstitutionalSpecialitiesSection(compact: true),

          const SizedBox(height: 18),

          // Mission Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.flag_outlined, color: AppTheme.forestGreen, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Our Mission',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  AppConstants.mission,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Contact Details
          Text(
            'Direct Inquiries',
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),

          _buildContactTile(
            icon: Icons.phone_rounded,
            title: 'Phone Consultation',
            subtitle: AppConstants.contactPhone,
            actionText: 'Call',
            onTap: () => PublicLinkUtils.callPhone(context),
          ),
          const SizedBox(height: 10),

          _buildContactTile(
            icon: Icons.chat_rounded,
            title: 'WhatsApp Admissions',
            subtitle: '+91 90612 92081',
            actionText: 'Chat',
            onTap: () => PublicLinkUtils.openWhatsApp(context),
          ),
          const SizedBox(height: 10),

          _buildContactTile(
            icon: Icons.email_outlined,
            title: 'Official Email',
            subtitle: AppConstants.contactEmail,
            actionText: 'Email',
            onTap: () => PublicLinkUtils.sendEmail(context),
          ),
          const SizedBox(height: 10),

          _buildContactTile(
            icon: Icons.location_on_outlined,
            title: 'Campus Location',
            subtitle: 'Pulamanthole, Malappuram, Kerala',
            actionText: 'Maps',
            onTap: () => PublicLinkUtils.openMap(context),
          ),

          const SizedBox(height: 22),

          const OfficialSocialCardsSection(),
        ],
      ),
    );
  }

  Widget _buildContactTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionText,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.mintAccent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppTheme.forestGreen, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: onTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.forestGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              actionText,
              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }


  // ==================== STREAM HELPERS ====================
  Stream<QuerySnapshot>? _getFacultyStream() {
    try {
      return FirebaseFirestore.instance.collection(AppConstants.facultyCollection).snapshots();
    } catch (_) {
      return null;
    }
  }

  Stream<QuerySnapshot>? _getBatchesStream() {
    try {
      return FirebaseFirestore.instance.collection(AppConstants.batchesCollection).snapshots();
    } catch (_) {
      return null;
    }
  }

  Widget _buildNoResultsNotice(String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: Column(
        children: [
          const Icon(Icons.search_off_rounded, size: 36, color: AppTheme.textMuted),
          const SizedBox(height: 8),
          Text(
            message,
            style: GoogleFonts.inter(fontSize: 12.5, color: AppTheme.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quick Filters',
                  style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    'All',
                    'Events',
                    'Achievements',
                    'Mudarris',
                    'Senior Scholars',
                    'Admissions',
                  ].map((filter) {
                    final isSel = _selectedCategory == filter;
                    return ChoiceChip(
                      label: Text(filter),
                      selected: isSel,
                      selectedColor: AppTheme.forestGreen,
                      labelStyle: TextStyle(
                        color: isSel ? Colors.white : AppTheme.textPrimary,
                        fontSize: 12,
                      ),
                      onSelected: (val) {
                        Navigator.pop(context);
                        setState(() {
                          _selectedCategory = filter;
                          if (filter == 'Mudarris' || filter == 'Senior Scholars') {
                            _currentTabIndex = 2;
                          } else if (filter == 'Events') {
                            _currentTabIndex = 1;
                          }
                        });
                        if (filter == 'Achievements') {
                          _openAchievementsGallery();
                        }
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
  void _handleBannerAction(_BannerAction action, [String? videoUrl]) {
    switch (action) {
      case _BannerAction.login:
        _navigateToLogin();
        break;
      case _BannerAction.mudarris:
        setState(() => _currentTabIndex = 2);
        break;
      case _BannerAction.vision:
        setState(() => _currentTabIndex = 3);
        break;
      case _BannerAction.externalVideo:
        if (videoUrl != null && videoUrl.isNotEmpty) {
          PublicLinkUtils.launchUrlString(
            context,
            videoUrl,
            mode: LaunchMode.externalApplication,
          );
        }
        break;
    }
  }
}

enum _BannerAction { login, mudarris, vision, externalVideo }

class _BannerItem {
  final String badge;
  final String title;
  final String subtitle;
  final String ctaText;
  final List<Color> gradientColors;
  final Color accentColor;
  final IconData icon;
  final _BannerAction action;
  final String videoUrl;

  const _BannerItem({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.ctaText,
    required this.gradientColors,
    required this.accentColor,
    required this.icon,
    required this.action,
    required this.videoUrl,
  });
}

class _QuickAction {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _QuickAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.bgColor,
    required this.iconColor,
    required this.onTap,
  });
}

/// Subtle loading shimmer widget in branded dark green (#1D4314)
class _VideoShimmerPlaceholder extends StatefulWidget {
  const _VideoShimmerPlaceholder({super.key});

  @override
  State<_VideoShimmerPlaceholder> createState() => _VideoShimmerPlaceholderState();
}

class _VideoShimmerPlaceholderState extends State<_VideoShimmerPlaceholder>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF1D4314),
                Color.lerp(
                  const Color(0xFF1D4314),
                  const Color(0xFF2B5F1F),
                  _animController.value,
                )!,
                const Color(0xFF132F0E),
              ],
            ),
          ),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(
                  Colors.white.withValues(alpha: 0.35),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
