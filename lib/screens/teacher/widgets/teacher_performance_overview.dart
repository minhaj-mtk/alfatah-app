import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../teacher_theme.dart';

/// Performance Overview (2x2 Grid + Overall Attendance)
/// matching Google Stitch HTML & Screenshot layout.
class TeacherPerformanceOverview extends StatelessWidget {
  final int todayClassesCount;
  final int totalClassesCount;
  final int marksRecordedCount;
  final int batchesCount;
  final String attendanceRate;
  final double attendanceProgressValue;
  final VoidCallback? onTodayClassesTap;
  final VoidCallback? onTotalClassesTap;
  final VoidCallback? onMarksTap;
  final VoidCallback? onBatchesTap;
  final VoidCallback? onAttendanceTap;
  final VoidCallback? onViewAnalyticsTap;

  const TeacherPerformanceOverview({
    super.key,
    required this.todayClassesCount,
    required this.totalClassesCount,
    required this.marksRecordedCount,
    required this.batchesCount,
    required this.attendanceRate,
    this.attendanceProgressValue = 0.813,
    this.onTodayClassesTap,
    this.onTotalClassesTap,
    this.onMarksTap,
    this.onBatchesTap,
    this.onAttendanceTap,
    this.onViewAnalyticsTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ─── SECTION HEADER: "PERFORMANCE OVERVIEW" + "View Analytics >" ────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'PERFORMANCE OVERVIEW',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF64748B),
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onViewAnalyticsTap ?? onAttendanceTap,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View Analytics',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: TeacherTheme.forestMedium,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: TeacherTheme.forestMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // ─── 2x2 (OR 4-COL ON TABLET/DESKTOP) STAT CARDS GRID ─────────────────
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isDesktopOrTablet = width >= 650;
            final crossAxisCount = isDesktopOrTablet ? 4 : 2;
            final aspectRatio = isDesktopOrTablet
                ? 1.45
                : (width < 360 ? 1.15 : (width < 420 ? 1.22 : 1.30));

            return GridView.count(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: aspectRatio,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                // Card 1: Today's Classes
                _buildStatCard(
                  title: "Today's Classes",
                  value: '$todayClassesCount',
                  icon: Icons.calendar_today_outlined,
                  isAmber: true,
                  badgeText: 'Active',
                  onTap: onTodayClassesTap,
                ),

                // Card 2: Total Classes
                _buildStatCard(
                  title: 'Total Classes',
                  value: '$totalClassesCount',
                  icon: Icons.book_outlined,
                  isAmber: false,
                  badgeText: 'Assigned',
                  onTap: onTotalClassesTap,
                ),

                // Card 3: Student Marks
                _buildStatCard(
                  title: 'Student Marks',
                  value: '$marksRecordedCount',
                  icon: Icons.star_rounded,
                  isAmber: true,
                  badgeText: 'Recorded',
                  onTap: onMarksTap,
                ),

                // Card 4: Batches
                _buildStatCard(
                  title: 'Batches',
                  value: '$batchesCount',
                  icon: Icons.folder_outlined,
                  isAmber: false,
                  badgeText: 'Active',
                  onTap: onBatchesTap,
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 12),

        // ─── FULL-WIDTH OVERALL ATTENDANCE CARD WITH CIRCULAR PROGRESS RING ─
        GestureDetector(
          onTap: onAttendanceTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFFE2E8F0).withValues(alpha: 0.85),
                width: 1.2,
              ),
              boxShadow: const [
                TeacherTheme.glassShadow,
              ],
            ),
            child: Builder(
              builder: (context) {
                // Compute attendance progress and percentage values
                double progress = attendanceProgressValue.clamp(0.0, 1.0);
                double percentNumber = progress * 100;
                try {
                  final cleaned = attendanceRate.replaceAll('%', '').trim();
                  final parsed = double.tryParse(cleaned);
                  if (parsed != null && parsed > 0) {
                    percentNumber = parsed;
                    progress = (parsed / 100).clamp(0.0, 1.0);
                  }
                } catch (_) {}

                final displayRate = attendanceRate.endsWith('%') ? attendanceRate : '$attendanceRate%';

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Left Side: Icon + Title + Big Bold Stat + Trend Chip
                    Expanded(
                      child: Row(
                        children: [
                          // Emerald analytics icon container
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFA7F3D0).withValues(alpha: 0.8),
                                width: 1,
                              ),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.bar_chart_rounded,
                                color: TeacherTheme.forestDark,
                                size: 24,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Titles & Stat Row
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Overall Attendance Rate',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      displayRate,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w900,
                                        color: const Color(0xFF0F172A),
                                        letterSpacing: -0.5,
                                        height: 1.1,
                                      ),
                                    ),
                                    // Trend Chip: ↑ +2.4% vs last week
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFD1FAE5),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: const Color(0xFFA7F3D0).withValues(alpha: 0.8),
                                          width: 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.arrow_upward_rounded,
                                            size: 11,
                                            color: Color(0xFF065F46),
                                          ),
                                          const SizedBox(width: 2),
                                          Flexible(
                                            child: Text(
                                              '+2.4% vs last week',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.plusJakartaSans(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: const Color(0xFF065F46),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Right Side: Sleek Modern Circular Progress Ring
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 62,
                          height: 62,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 6.5,
                            strokeCap: StrokeCap.round, // Soft rounded ends
                            backgroundColor: const Color(0xFFE5EEE6),
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF1D4225)),
                          ),
                        ),
                        Text(
                          '${percentNumber.toStringAsFixed(0)}%',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    String? title,
    String? label,
    required String value,
    required IconData icon,
    required bool isAmber,
    String? badgeText,
    String? statusLabel,
    VoidCallback? onTap,
  }) {
    final cardTitle = title ?? label ?? '';
    final cardBadgeText = badgeText ?? statusLabel ?? '';

    // Styling according to Stitch HTML spec
    final iconBgColor = isAmber ? const Color(0xFFFFFBEB) : const Color(0xFFECFDF5);
    final iconBorderColor = isAmber
        ? const Color(0xFFFDE68A).withValues(alpha: 0.6)
        : const Color(0xFFA7F3D0).withValues(alpha: 0.6);
    final iconColor = isAmber ? const Color(0xFFB45309) : TeacherTheme.forestMedium;

    final badgeBgColor = isAmber
        ? const Color(0xFFFEF3C7)
        : const Color(0xFFD1FAE5);
    final badgeBorderColor = isAmber ? const Color(0xFFFDE68A) : const Color(0xFFA7F3D0);
    final badgeTextColor = isAmber ? const Color(0xFF78350F) : const Color(0xFF065F46);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: const Color(0xFFE2E8F0).withValues(alpha: 0.85),
            width: 1.2,
          ),
          boxShadow: const [
            TeacherTheme.glassShadow,
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Row: Title + Icon Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    cardTitle, // e.g. "Today's Classes"
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF475569), // slate-600
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: iconBgColor, // soft tinted background e.g. Color(0xFFFFFBEB)
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: iconBorderColor, width: 1),
                  ),
                  child: Center(
                    child: Icon(icon, size: 16, color: iconColor),
                  ),
                ),
              ],
            ),
            // Centered Metric Number and Status Badge Section
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Large Prominent Centered Metric Number with FittedBox protection
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value, // e.g. "1", "3"
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.0,
                        color: const Color(0xFF0F172A),
                        height: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Centered Status Pill Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeBgColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: badgeBorderColor, width: 0.8),
                    ),
                    child: Text(
                      cardBadgeText, // e.g. "Active", "Assigned"
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: badgeTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
