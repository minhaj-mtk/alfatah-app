import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../../../core/route_guard.dart';
import '../../../core/responsive_utils.dart';
import '../../../models/hero_banner_model.dart';
import '../../../services/hero_banner_service.dart';
import '../../admin/widgets/banner_management_dialog.dart';
import '../utils/public_link_utils.dart';

/// Landing Page Hero Banner featuring an auto-advancing, seamless background
/// video playlist driven by Firestore `hero_banners` (with built-in fallback)
/// and dark green gradient overlay (#1D4314).
class PublicHeroBanner extends StatefulWidget {
  final VoidCallback? onExploreProgramsTap;
  final bool isAdminSession;

  const PublicHeroBanner({
    super.key,
    this.onExploreProgramsTap,
    this.isAdminSession = false,
  });

  @override
  State<PublicHeroBanner> createState() => _PublicHeroBannerState();
}

class _PublicHeroBannerState extends State<PublicHeroBanner>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final HeroBannerService _bannerService = HeroBannerService();
  StreamSubscription<List<HeroBannerModel>>? _bannersSub;

  List<String> _videoUrls = List<String>.from(
    HeroBannerService.defaultBuiltInVideoUrls,
  );
  int _currentVideoIndex = 0;
  String? _currentVideoUrl;
  String? _activeYouTubeId;
  String? _activeYouTubeUrl;
  int _videoLoadSeq = 0;

  VideoPlayerController? _currentController;
  final List<VideoPlayerController> _controllersToDispose = [];
  Timer? _retryTimer;
  Timer? _slideAdvanceTimer;

  @override
  void initState() {
    super.initState();
    _initControllerForIndex(0);
    _bannersSub = _bannerService.streamBanners(activeOnly: true).listen(
      (banners) {
        if (!mounted) return;
        final customUrls = banners
            .map((b) => b.videoUrl.trim())
            .where((u) => u.isNotEmpty)
            .toList();
        final resolved = customUrls.isEmpty
            ? List<String>.from(HeroBannerService.defaultBuiltInVideoUrls)
            : customUrls;
        if (!listEquals(_videoUrls, resolved)) {
          _videoUrls = resolved;
          if (_currentVideoIndex >= _videoUrls.length) {
            _currentVideoIndex = 0;
          }
          _initControllerForIndex(_currentVideoIndex);
        }
      },
      onError: (_) {},
    );
  }

  void _scheduleSlideAdvanceIfMulti() {
    _slideAdvanceTimer?.cancel();
    if (_videoUrls.length > 1) {
      _slideAdvanceTimer = Timer(const Duration(seconds: 10), () {
        if (mounted) _advanceToNextVideo();
      });
    }
  }

  /// Loads only the active slide video cleanly with muted looping.
  Future<void> _initControllerForIndex(int index) async {
    if (!mounted || _videoUrls.isEmpty) return;
    final safeIndex = index % _videoUrls.length;
    final targetUrl = _videoUrls[safeIndex];

    _retryTimer?.cancel();
    _slideAdvanceTimer?.cancel();

    final alreadyPlayingSame = targetUrl == _currentVideoUrl &&
        ((_currentController != null &&
                _currentController!.value.isInitialized) ||
            _activeYouTubeId != null);
    if (alreadyPlayingSame) {
      if (_currentVideoIndex != safeIndex) {
        setState(() => _currentVideoIndex = safeIndex);
      }
      _scheduleSlideAdvanceIfMulti();
      return;
    }

    final reqSeq = ++_videoLoadSeq;
    final ytId = HeroBannerModel.extractYouTubeId(targetUrl);
    if (ytId != null) {
      final oldController = _currentController;
      setState(() {
        _currentVideoIndex = safeIndex;
        _currentVideoUrl = targetUrl;
        _activeYouTubeId = ytId;
        _activeYouTubeUrl = targetUrl;
        _currentController = null;
      });
      if (oldController != null) {
        _safeDispose(oldController);
      }
      _scheduleSlideAdvanceIfMulti();
      return;
    }

    final newController = VideoPlayerController.networkUrl(
      Uri.parse(targetUrl),
    );

    try {
      await newController.initialize();
      if (!mounted || reqSeq != _videoLoadSeq) {
        newController.dispose();
        return;
      }

      // REQUIRED: Must be muted and looped cleanly for Web/APK hero playback
      await newController.setVolume(0.0);
      await newController.setLooping(true);
      await newController.play();

      final oldController = _currentController;
      if (!mounted || reqSeq != _videoLoadSeq) {
        newController.dispose();
        return;
      }

      setState(() {
        _currentVideoIndex = safeIndex;
        _currentVideoUrl = targetUrl;
        _activeYouTubeId = null;
        _activeYouTubeUrl = null;
        _currentController = newController;
      });

      _scheduleSlideAdvanceIfMulti();

      if (oldController != null) {
        _safeDispose(oldController);
      }
    } catch (error) {
      try {
        newController.dispose();
      } catch (_) {}
      if (kDebugMode) {
        debugPrint("Hero Video Player initialization error ($targetUrl): $error");
      }
      if (mounted && reqSeq == _videoLoadSeq && _videoUrls.length > 1) {
        _retryTimer?.cancel();
        _retryTimer = Timer(const Duration(seconds: 2), () {
          if (mounted && reqSeq == _videoLoadSeq) {
            _advanceToNextVideo();
          }
        });
      }
    }
  }

  void _advanceToNextVideo() {
    if (!mounted || _videoUrls.isEmpty) return;
    final nextIndex = (_currentVideoIndex + 1) % _videoUrls.length;
    _initControllerForIndex(nextIndex);
  }

  void _safeDispose(VideoPlayerController controller) {
    _controllersToDispose.add(controller);
    Future.delayed(const Duration(milliseconds: 750), () {
      if (_controllersToDispose.contains(controller)) {
        _controllersToDispose.remove(controller);
        try {
          controller.dispose();
        } catch (_) {}
      }
    });
  }

  @override
  void dispose() {
    _bannersSub?.cancel();
    _retryTimer?.cancel();
    _slideAdvanceTimer?.cancel();
    _currentController?.dispose();
    _currentController = null;
    for (final c in _controllersToDispose) {
      try {
        c.dispose();
      } catch (_) {}
    }
    _controllersToDispose.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final width = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(width);
    final isSmall = ResponsiveUtils.isSmallMobile(width);

    final controller = _currentController;
    final bool isReady = controller != null && controller.value.isInitialized;

    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(
        horizontal: isSmall ? 8 : (isMobile ? 12 : 24),
        vertical: 12,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F260A).withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // ==================== LAYER 1: BACKGROUND VIDEO PLAYLIST ====================
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 600),
                switchInCurve: Curves.easeIn,
                switchOutCurve: Curves.easeOut,
                child: _activeYouTubeId != null
                    ? Image.network(
                        'https://img.youtube.com/vi/$_activeYouTubeId/hqdefault.jpg',
                        key: ValueKey<String>('yt_${_activeYouTubeId!}'),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const _VideoShimmerPlaceholder(
                          key: ValueKey<String>('shimmer_yt_err'),
                        ),
                      )
                    : (isReady
                        ? SizedBox.expand(
                            key: ValueKey<String>(_currentVideoUrl ?? '$_currentVideoIndex'),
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

            // ==================== LAYER 2: BRANDED DARK GREEN OVERLAY ====================
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF1D4314).withValues(alpha: 0.82),
                      const Color(0xFF0F260A).withValues(alpha: 0.72),
                    ],
                  ),
                ),
              ),
            ),

            // ==================== LAYER 3: FOREGROUND UI CONTENT ====================
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isSmall ? 16 : (isMobile ? 24 : 48),
                vertical: isSmall ? 40 : (isMobile ? 56 : 72),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // TOP STATUS & LOCATION BADGES
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          // 1. Admission Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withValues(alpha: 0.20),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withValues(alpha: 0.50),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFD4AF37),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'ADMISSIONS OPEN 2026-27',
                                  style: GoogleFonts.inter(
                                    fontSize: isSmall ? 11 : 12,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFF9E8A2),
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // 2. Campus Location Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 10,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  size: 16,
                                  color: Color(0xFFC8E6C9), // Soft mint green
                                ),
                                Text(
                                  AppConstants.campusLocation,
                                  style: GoogleFonts.inter(
                                    fontSize: isSmall ? 12 : 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                Container(
                                  width: 4,
                                  height: 4,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFC8E6C9),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                Text(
                                  'KERALA',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFC8E6C9),
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // ARABIC TITLE & CALLIGRAPHY
                      Text(
                        AppConstants.arabicName,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.amiri(
                          fontSize: isSmall ? 38 : (isMobile ? 48 : 64),
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFAF9F6), // Warm white
                          height: 1.15,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        AppConstants.arabicTitle,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.amiri(
                          fontSize: isSmall ? 18 : (isMobile ? 22 : 26),
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFD4EAD4), // Light mint arabic subtitle
                          letterSpacing: 0.5,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ENGLISH HEADING
                      Text(
                        'AL FATAH\nINTEGRATED DARS',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: isSmall ? 24 : (isMobile ? 32 : 42),
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.6,
                          height: 1.15,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        'Masjidul Fatah, Pulamanthole',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: isSmall ? 13 : (isMobile ? 15 : 17),
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFD4EAD4),
                          letterSpacing: 0.4,
                        ),
                      ),

                      const SizedBox(height: 18),

                      // INSTITUTION TAGLINE / SUBTITLE DESCRIPTION
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 820),
                        child: Text(
                          AppConstants.tagline,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: isSmall ? 13 : (isMobile ? 14 : 16),
                            fontWeight: FontWeight.w400,
                            color: Colors.white.withValues(alpha: 0.92),
                            height: 1.6,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),

                      const SizedBox(height: 34),

                      // QUICK ACTION BUTTONS
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          // 1. Inquire (WhatsApp / Admission Inquiry)
                          ElevatedButton.icon(
                            onPressed: () => PublicLinkUtils.openWhatsApp(context),
                            icon: const Icon(Icons.help_outline_rounded, size: 18),
                            label: Text(
                              'Inquire',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD4AF37),
                              foregroundColor: const Color(0xFF1D4314),
                              elevation: 3,
                              shadowColor: Colors.black.withValues(alpha: 0.25),
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),

                          // 2. Portal Login
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pushNamed(context, AppRoutes.login);
                            },
                            icon: const Icon(Icons.vpn_key_outlined, size: 18, color: Color(0xFFC8E6C9)),
                            label: Text(
                              'Portal Login',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFC8E6C9),
                                letterSpacing: 0.3,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white.withValues(alpha: 0.08),
                              side: const BorderSide(color: Color(0xFFC8E6C9), width: 1.4),
                              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),

                          // 3. Call Now
                          ElevatedButton.icon(
                            onPressed: () => PublicLinkUtils.callPhone(context),
                            icon: const Icon(Icons.call_rounded, size: 18),
                            label: Text(
                              'Call Now',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppTheme.forestGreen,
                              elevation: 3,
                              shadowColor: Colors.black.withValues(alpha: 0.25),
                              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),

                          // 4. Open Map
                          OutlinedButton.icon(
                            onPressed: () => PublicLinkUtils.openMap(context),
                            icon: const Icon(Icons.map_outlined, size: 18, color: Colors.white),
                            label: Text(
                              'Open Map',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 0.3,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white.withValues(alpha: 0.12),
                              side: const BorderSide(color: Colors.white, width: 1.5),
                              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (_videoUrls.length > 1) ...[
                        const SizedBox(height: 28),

                        // PLAYLIST PROGRESS / DOT INDICATOR
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_videoUrls.length, (idx) {
                            final isActive = _currentVideoIndex == idx;
                            return GestureDetector(
                              onTap: () {
                                if (_currentVideoIndex != idx) {
                                  _initControllerForIndex(idx);
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                width: isActive ? 26 : 8,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? const Color(0xFFD4AF37)
                                      : Colors.white.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],

                      const SizedBox(height: 36),

                      // HIGHLIGHT PILLARS STRIP
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isSmall ? 16 : 24,
                          vertical: 18,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                            width: 1,
                          ),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceAround,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: isSmall ? 16 : 32,
                          runSpacing: 16,
                          children: const [
                            _StatBadge(
                              icon: Icons.menu_book_rounded,
                              title: 'Authentic Dars',
                              subtitle: 'Alfia & Zanjaan Kitabs',
                            ),
                            _StatBadge(
                              icon: Icons.account_balance_rounded,
                              title: 'School Integrated',
                              subtitle: 'High School Curricula',
                            ),
                            _StatBadge(
                              icon: Icons.psychology_rounded,
                              title: 'Expert Mudarris',
                              subtitle: 'Scholarly Mentorship',
                            ),
                            _StatBadge(
                              icon: Icons.star_border_purple500_rounded,
                              title: 'Moral Tarbiyah',
                              subtitle: 'Spiritual Discipline',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Admin Quick Banner Manager Button
            if (widget.isAdminSession)
              Positioned(
                top: 14,
                right: 14,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => BannerManagementDialog.show(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.video_collection_rounded,
                            size: 15,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Manage Banners',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // YouTube External Watch Pill (when active slide is a YouTube link)
            if (_activeYouTubeUrl != null)
              Positioned(
                bottom: 14,
                right: 16,
                child: InkWell(
                  onTap: () => PublicLinkUtils.launchUrlString(
                    context,
                    _activeYouTubeUrl!,
                    mode: LaunchMode.externalApplication,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB91C1C).withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.play_arrow_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Watch on YouTube',
                          style: GoogleFonts.inter(
                            fontSize: 11,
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
    );
  }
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
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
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

class _StatBadge extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _StatBadge({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: const Color(0xFFC8E6C9)),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              subtitle,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: Colors.white70,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
