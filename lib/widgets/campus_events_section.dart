import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/campus_event_model.dart';
import '../services/campus_event_service.dart';
import '../utils/cloudinary_utils.dart';
import '../screens/public/campus_event_details_screen.dart';

/// Interactive "Campus Events & Fest" showcase section
/// used across Public Landing Page, Teacher Dashboard, and Student Dashboard.
class CampusEventsSection extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final String title;
  final int? limit;
  final VoidCallback? onViewAllTap;
  final bool verticalList;
  final bool showEmptyState;

  const CampusEventsSection({
    super.key,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.title = 'Campus Events & Fest',
    this.limit,
    this.onViewAllTap,
    this.verticalList = false,
    this.showEmptyState = false,
  });

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CampusEventModel>>(
      stream: CampusEventService().streamEvents(limit: limit),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          if (!showEmptyState) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: padding,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: _mintBg,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.celebration_rounded,
                      size: 28,
                      color: _forestGreen,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No Campus Events Yet',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Upcoming fests, seminars, and campus programs will appear here.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final events = snapshot.data!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── SECTION HEADER ──────────────────────────────────────────────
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
                      Icons.celebration_rounded,
                      color: _forestGreen,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  if (onViewAllTap != null)
                    InkWell(
                      onTap: onViewAllTap,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _mintBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${events.length} ${events.length == 1 ? 'Event' : 'Events'}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _forestGreen,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ─── VERTICAL LIST (PROGRAMS TAB) OR INTERACTIVE CAROUSEL ────────
            if (verticalList)
              Padding(
                padding: padding,
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: events.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    return CampusEventCard(
                      event: events[index],
                      width: double.infinity,
                      isFocused: true,
                    );
                  },
                ),
              )
            else
              _CampusEventsCarousel(events: events),
          ],
        );
      },
    );
  }
}

class _CampusEventsCarousel extends StatefulWidget {
  final List<CampusEventModel> events;

  const _CampusEventsCarousel({required this.events});

  @override
  State<_CampusEventsCarousel> createState() => _CampusEventsCarouselState();
}

class _CampusEventsCarouselState extends State<_CampusEventsCarousel> {
  static const Color _forestGreen = Color(0xFF1D4314);

  PageController? _pageController;
  double? _lastViewportFraction;
  int _currentIndex = 0;

  double _resolveViewportFraction(double screenWidth) {
    if (screenWidth >= 1000) return 0.36;
    if (screenWidth >= 680) return 0.56;
    return 0.82;
  }

  void _ensureController(double viewportFraction) {
    if (_pageController != null && _lastViewportFraction == viewportFraction) {
      return;
    }
    final initialPage = _currentIndex.clamp(0, widget.events.length - 1);
    _pageController?.dispose();
    _lastViewportFraction = viewportFraction;
    _pageController = PageController(
      viewportFraction: viewportFraction,
      initialPage: initialPage,
    );
  }

  @override
  void didUpdateWidget(covariant _CampusEventsCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_currentIndex >= widget.events.length && widget.events.isNotEmpty) {
      _currentIndex = widget.events.length - 1;
    }
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final textScale = media.textScaler.scale(1.0).clamp(1.0, 1.35);
    final viewportFraction = _resolveViewportFraction(screenWidth);
    _ensureController(viewportFraction);
    final controller = _pageController!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 308.0 * textScale + 22.0,
          child: PageView.builder(
            controller: controller,
            physics: const BouncingScrollPhysics(),
            padEnds: false,
            itemCount: widget.events.length,
            onPageChanged: (index) {
              if (mounted) {
                setState(() => _currentIndex = index);
              }
            },
            itemBuilder: (context, index) {
              return AnimatedBuilder(
                animation: controller,
                builder: (context, child) {
                  double pageOffset = _currentIndex.toDouble();
                  if (controller.hasClients && controller.position.haveDimensions) {
                    pageOffset = controller.page ?? _currentIndex.toDouble();
                  }
                  final double distance = (pageOffset - index).abs().clamp(0.0, 1.0);
                  final double scale = 1.0 - (distance * 0.05);
                  final double opacity = 1.0 - (distance * 0.10);

                  final double leftPad = index == 0 ? 16.0 : 8.0;
                  final double rightPad = index == widget.events.length - 1 ? 16.0 : 4.0;

                  return Align(
                    alignment: Alignment.topCenter,
                    child: Transform.scale(
                      alignment: Alignment.centerLeft,
                      scale: scale,
                      child: Opacity(
                        opacity: opacity,
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: leftPad,
                            right: rightPad,
                            top: 4,
                            bottom: 14,
                          ),
                          child: CampusEventCard(
                            event: widget.events[index],
                            width: double.infinity,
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

        // ─── BOTTOM ANIMATED PAGINATION DOTS ────────────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.events.length, (idx) {
            final isActive = idx == _currentIndex;
            return GestureDetector(
              onTap: () {
                if (controller.hasClients) {
                  controller.animateToPage(
                    idx,
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                  );
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: isActive ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: isActive ? _forestGreen : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class CampusEventCard extends StatelessWidget {
  final CampusEventModel event;
  final double width;
  final bool isFocused;

  const CampusEventCard({
    super.key,
    required this.event,
    this.width = 300,
    this.isFocused = true,
  });

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  @override
  Widget build(BuildContext context) {
    final coverUrl = event.imageUrls.isNotEmpty ? event.imageUrls.first : null;
    final dateText = event.dateTimeText.isNotEmpty ? event.dateTimeText : 'Upcoming';
    final venueText = event.venue.isNotEmpty ? event.venue : 'Masjid Al Fatah';
    final footerBadge = event.shortHighlight.isNotEmpty
        ? event.shortHighlight
        : (event.statusBadge.isNotEmpty ? event.statusBadge : 'Open for All');

    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35);

    return SizedBox(
      width: width,
      height: 308.0 * textScale,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        elevation: 0,
        child: InkWell(
          onTap: () => CampusEventDetailsScreen.show(context, event),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isFocused ? 0.05 : 0.025),
                  blurRadius: isFocused ? 16 : 8,
                  offset: Offset(0, isFocused ? 6 : 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─── EDGE-TO-EDGE TOP COVER IMAGE ───────────────────────────
                SizedBox(
                  height: 165,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                        child: coverUrl != null && coverUrl.isNotEmpty
                            ? Image.network(
                                optimizeCloudinaryUrl(coverUrl, width: 900),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _buildImagePlaceholder(),
                              )
                            : _buildImagePlaceholder(),
                      ),

                      // Subtle bottom dark gradient scrim for badge legibility
                      IgnorePointer(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.08),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.34),
                                ],
                                stops: const [0.0, 0.45, 1.0],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Top-Left Frosted Category Badge
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            event.category.toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: _forestGreen,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ),
                      ),

                      // Bottom-Center Inner Image Dots (when multiple photos exist)
                      if (event.imageUrls.length > 1)
                        Positioned(
                          bottom: 10,
                          left: 0,
                          right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              event.imageUrls.length.clamp(0, 4),
                              (dotIdx) => Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                                width: dotIdx == 0 ? 12 : 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: dotIdx == 0
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Bottom-Right Frosted Dark Photo Count Pill
                      if (event.imageUrls.isNotEmpty)
                        Positioned(
                          bottom: 10,
                          right: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.photo_library_rounded,
                                  size: 11,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${event.imageUrls.length}',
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
                    ],
                  ),
                ),

                // ─── CARD BODY ──────────────────────────────────────────────
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Clean Sans-Serif Event Title (1 line with ellipsis)
                        Text(
                          event.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Compact Single-Line Metadata Row: Date • Venue
                        Text.rich(
                          TextSpan(
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF64748B),
                            ),
                            children: [
                              const WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: EdgeInsets.only(right: 4),
                                  child: Icon(
                                    Icons.calendar_today_rounded,
                                    size: 12.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              TextSpan(text: dateText),
                              const TextSpan(
                                text: '  •  ',
                                style: TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: EdgeInsets.only(right: 3),
                                  child: Icon(
                                    Icons.location_on_outlined,
                                    size: 13.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              TextSpan(text: venueText),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),

                        const Spacer(),

                        // Thin Divider
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: Color(0xFFF1F5F9),
                        ),
                        const SizedBox(height: 10),

                        // Footer Row: Status/Highlight Pill on left + Compact Pill Button on right
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: _mintBg,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.verified_rounded,
                                        size: 13,
                                        color: _forestGreen,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          footerBadge,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: _forestGreen,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton(
                              onPressed: () => CampusEventDetailsScreen.show(context, event),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _forestGreen,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                minimumSize: const Size(0, 34),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              child: Text(
                                'View Details',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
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

  Widget _buildImagePlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D4314), Color(0xFF2E6520)],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.celebration_rounded,
          size: 40,
          color: Colors.white.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}
