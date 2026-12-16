import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/student_achievement_model.dart';
import '../screens/public/student_achievement_details_sheet.dart';
import '../screens/public/student_achievements_gallery_screen.dart';
import '../services/firestore_service.dart';
import '../utils/cloudinary_utils.dart';

/// Public Landing Page "Student Achievements" showcase carousel section.
/// Automatically hides cleanly whenever `student_achievements` is empty.
class StudentAchievementsSection extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry sectionMargin;
  final String title;
  final String searchQuery;
  final VoidCallback? onViewAllTap;

  const StudentAchievementsSection({
    super.key,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.sectionMargin = EdgeInsets.zero,
    this.title = 'Student Achievements',
    this.searchQuery = '',
    this.onViewAllTap,
  });

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<StudentAchievement>>(
      stream: FirestoreService().streamAchievements(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const SizedBox.shrink();
        }

        final q = searchQuery.trim().toLowerCase();
        final achievements = q.isEmpty
            ? snapshot.data!
            : snapshot.data!.where((a) {
                return a.studentName.toLowerCase().contains(q) ||
                    a.achievementTitle.toLowerCase().contains(q) ||
                    a.batchName.toLowerCase().contains(q) ||
                    a.category.toLowerCase().contains(q) ||
                    a.description.toLowerCase().contains(q) ||
                    a.yearOrDate.toLowerCase().contains(q);
              }).toList();

        if (achievements.isEmpty) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: sectionMargin,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // Section Header
            Padding(
              padding: padding,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: _mintBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.emoji_events_rounded,
                      color: _forestGreen,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _mintBg,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            'HONORS',
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: _forestGreen,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: onViewAllTap ??
                        () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  const StudentAchievementsGalleryScreen(),
                            ),
                          );
                        },
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View All',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _forestGreen,
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: _forestGreen,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Center-Focused Carousel
            _StudentAchievementsCarousel(achievements: achievements),
          ],
        ),
        );
      },
    );
  }
}

class _StudentAchievementsCarousel extends StatefulWidget {
  final List<StudentAchievement> achievements;

  const _StudentAchievementsCarousel({required this.achievements});

  @override
  State<_StudentAchievementsCarousel> createState() =>
      _StudentAchievementsCarouselState();
}

class _StudentAchievementsCarouselState
    extends State<_StudentAchievementsCarousel> {
  static const Color _forestGreen = Color(0xFF1D4314);

  PageController? _pageController;
  double? _lastViewportFraction;
  int _currentIndex = 0;

  double _resolveViewportFraction(double screenWidth) {
    if (screenWidth >= 1000) return 0.34;
    if (screenWidth >= 680) return 0.52;
    return 0.78;
  }

  void _ensureController(double viewportFraction) {
    if (_pageController != null &&
        _lastViewportFraction == viewportFraction) {
      return;
    }
    final initialPage =
        _currentIndex.clamp(0, widget.achievements.length - 1);
    _pageController?.dispose();
    _lastViewportFraction = viewportFraction;
    _pageController = PageController(
      viewportFraction: viewportFraction,
      initialPage: initialPage,
    );
  }

  @override
  void didUpdateWidget(covariant _StudentAchievementsCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_currentIndex >= widget.achievements.length &&
        widget.achievements.isNotEmpty) {
      _currentIndex = widget.achievements.length - 1;
    }
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    final controller = _pageController;
    if (controller == null || !controller.hasClients) return;
    final target = index.clamp(0, widget.achievements.length - 1);
    controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final textScale = media.textScaler.scale(1.0).clamp(1.0, 1.35);
    final cardHeight = 190.0 + (196.0 * textScale);
    final viewportFraction = _resolveViewportFraction(screenWidth);
    _ensureController(viewportFraction);
    final controller = _pageController!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: cardHeight + 24.0,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              },
            ),
            child: PageView.builder(
              controller: controller,
              physics: const BouncingScrollPhysics(),
              padEnds: true,
              itemCount: widget.achievements.length,
              onPageChanged: (idx) {
                if (mounted) {
                  setState(() => _currentIndex = idx);
                }
              },
              itemBuilder: (context, index) {
                return AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) {
                    double pageOffset = _currentIndex.toDouble();
                    if (controller.hasClients &&
                        controller.position.haveDimensions) {
                      pageOffset = controller.page ?? _currentIndex.toDouble();
                    }
                    final distance =
                        (pageOffset - index).abs().clamp(0.0, 1.0);
                    final scale = 1.0 - (distance * 0.06);
                    final opacity = 1.0 - (distance * 0.14);

                    return Align(
                      alignment: Alignment.topCenter,
                      child: Transform.scale(
                        alignment: Alignment.center,
                        scale: scale,
                        child: Opacity(
                          opacity: opacity,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 6,
                            ),
                            child: StudentAchievementCard(
                              achievement: widget.achievements[index],
                              fixedHeight: cardHeight,
                              isFocused: distance < 0.35,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),

        if (widget.achievements.length > 1) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (screenWidth >= 680)
                IconButton(
                  onPressed: _currentIndex > 0
                      ? () => _goToPage(_currentIndex - 1)
                      : null,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.chevron_left_rounded, size: 22),
                  color: _forestGreen,
                ),
              ...List.generate(widget.achievements.length, (idx) {
                final isActive = idx == _currentIndex;
                return GestureDetector(
                  onTap: () => _goToPage(idx),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: isActive ? 22 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: isActive
                          ? _forestGreen
                          : const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                );
              }),
              if (screenWidth >= 680)
                IconButton(
                  onPressed: _currentIndex < widget.achievements.length - 1
                      ? () => _goToPage(_currentIndex + 1)
                      : null,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.chevron_right_rounded, size: 22),
                  color: _forestGreen,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Noorani Emerald & Ivory achievement card shared between carousel and gallery.
class StudentAchievementCard extends StatelessWidget {
  final StudentAchievement achievement;
  final double? fixedHeight;
  final bool isFocused;

  const StudentAchievementCard({
    super.key,
    required this.achievement,
    this.fixedHeight,
    this.isFocused = true,
  });

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);
  static const Color _ivoryCard = Color(0xFFFCFBF7);

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    final hasPhoto = a.photoUrl.isNotEmpty;
    final batchLabel = a.batchName.isNotEmpty ? a.batchName : 'Al Fatah Dars';

    final bodyContent = Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: fixedHeight != null ? MainAxisSize.max : MainAxisSize.min,
        children: [
          // Student Name paired inline with circular green verified badge
          Row(
            children: [
              Flexible(
                child: Text(
                  a.studentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(
                  color: _forestGreen,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 12,
                ),
              ),
            ],
          ),

          const SizedBox(height: 5),

          // Achievement Title in Emerald Green
          Text(
            a.achievementTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: _forestGreen,
              height: 1.3,
            ),
          ),

          if (a.description.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              a.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: const Color(0xFF64748B),
                height: 1.35,
              ),
            ),
          ],

          if (fixedHeight != null) const Spacer() else const SizedBox(height: 12),

          const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFEAEFEA),
          ),
          const SizedBox(height: 10),

          // Bottom Metadata Row: Batch on Left + Category Pill on Right
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.school_rounded,
                      size: 14,
                      color: _forestGreen,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        batchLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _mintBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _forestGreen.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.emoji_events_rounded,
                        size: 12.5,
                        color: _forestGreen,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          a.category.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: _forestGreen,
                            letterSpacing: 0.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return SizedBox(
      height: fixedHeight,
      width: double.infinity,
      child: Material(
        color: _ivoryCard,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: () => StudentAchievementDetailsSheet.show(context, a),
          borderRadius: BorderRadius.circular(24),
          child: Container(
            decoration: BoxDecoration(
              color: _ivoryCard,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFFE5EAE1),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: _forestGreen.withValues(alpha: isFocused ? 0.08 : 0.03),
                  blurRadius: isFocused ? 18 : 8,
                  offset: Offset(0, isFocused ? 7 : 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize:
                  fixedHeight != null ? MainAxisSize.max : MainAxisSize.min,
              children: [
                // Top Rounded Photo (height: 190, BorderRadius 18)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: SizedBox(
                    height: 190,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: hasPhoto
                              ? Image.network(
                                  optimizeCloudinaryUrl(a.photoUrl, width: 900),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _buildPlaceholder(a.studentName),
                                )
                              : _buildPlaceholder(a.studentName),
                        ),
                        if (a.yearOrDate.isNotEmpty)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                a.yearOrDate,
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                if (fixedHeight != null)
                  Expanded(child: bodyContent)
                else
                  bodyContent,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholder(String name) {
    final trimmed = name.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : 'A';
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D4314), Color(0xFF2E6520)],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.emoji_events_rounded,
                size: 38,
                color: Color(0xFFD4AF37),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              initial,
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
