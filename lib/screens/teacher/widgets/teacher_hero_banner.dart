import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Noorani Emerald Welcome Card with Deep Forest Emerald Palette.
class TeacherHeroBanner extends StatelessWidget {
  final String teacherName;
  final int todayClassesCount;
  final VoidCallback? onDailyReportTap;
  final VoidCallback? onProjectsTap;
  final VoidCallback? onMarksTap;
  final VoidCallback onClassesTap;

  const TeacherHeroBanner({
    super.key,
    required this.teacherName,
    required this.todayClassesCount,
    this.onDailyReportTap,
    this.onProjectsTap,
    this.onMarksTap,
    required this.onClassesTap,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmall = screenWidth < 380;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF17381D), // Deep rich forest green
            Color(0xFF1D4225),
            Color(0xFF112F1C), // Dark Islamic emerald core
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D4225).withValues(alpha: 0.35),
            blurRadius: 25,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(
          color: const Color(0xFF286B41).withValues(alpha: 0.30),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Subtle Arabic Calligraphy Watermark Overlay covering entire card
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.08, // Subtle and soft so text remains AAA readable
                  child: Image.asset(
                    'assets/images/arabic_calligraphy.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    color: Colors.white,
                    colorBlendMode: BlendMode.srcIn,
                  ),
                ),
              ),
            ),

            // Foreground Content
            Padding(
              padding: EdgeInsets.all(isSmall ? 14 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Row: Institution Icon + Titles
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Academy Logo Frosted Badge (w-12 h-12 rounded-2xl bg-white/10)
                      Container(
                        width: isSmall ? 42 : 48,
                        height: isSmall ? 42 : 48,
                        padding: EdgeInsets.all(isSmall ? 7 : 9),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Image.asset(
                            'assets/images/logo_icon.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) => const Icon(
                              Icons.school_rounded,
                              color: Color(0xFFA7F3D0),
                              size: 24,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 14),

                      // Text info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Greeting text: Pure crisp white, FontWeight.w800, fontSize: 16.5
                            Text(
                              'Welcome back, $teacherName 👋',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: isSmall ? 15 : 16.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.3,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 3),

                            // Arabic subtitle: Soft golden yellow, fontFamily: 'Amiri', fontSize: 12
                            Text(
                              'مسجد الفتح • الأكاديمية الإسلامية',
                              textDirection: TextDirection.rtl,
                              style: GoogleFonts.amiri(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFFDE68A),
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Scheduled class pill: bg white/15, text Color(0xFFD1FAE5)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.15),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF34D399),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      '$todayClassesCount ${todayClassesCount == 1 ? 'Class' : 'Classes'} Scheduled Today',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFFD1FAE5),
                                      ),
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

                  const SizedBox(height: 18),

                  // ─── ACTION BUTTON GRID (2 COLUMNS) ────────────────────────
                  Row(
                    children: [
                      // 1. "Daily Report" Button: Crisp solid white fill, dark text, report icon
                      Expanded(
                        child: GestureDetector(
                          onTap: onDailyReportTap ?? onMarksTap,
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.90),
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.10),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.assignment_turned_in_rounded,
                                  size: 16,
                                  color: Color(0xFF1D4314),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Daily Report',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: isSmall ? 11 : 12,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 10),

                      // 2. "My Classes" Button: Translucent glass pill, white text, book icon
                      Expanded(
                        child: GestureDetector(
                          onTap: onClassesTap,
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFF34D399).withValues(alpha: 0.30),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  '📖',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'My Classes',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: isSmall ? 11 : 12,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (onProjectsTap != null) ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: onProjectsTap,
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFA7F3D0).withValues(alpha: 0.35),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.work_outline_rounded,
                              size: 16,
                              color: Color(0xFFA7F3D0),
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                'Projects & Assignments • Assign, Grade & PDF',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: isSmall ? 11.5 : 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: Color(0xFFA7F3D0),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
