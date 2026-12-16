import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'admin_shell_screen.dart';
import '../../providers/academic_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/mark_provider.dart';
import '../../models/class_model.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/app_logo.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';
import 'widgets/banner_management_dialog.dart';

class AdminDashboardScreen extends StatelessWidget {
  final bool embedded;
  const AdminDashboardScreen({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);
    final attendanceProv = Provider.of<AttendanceProvider>(context);
    final markProv = Provider.of<MarkProvider>(context);

    final totalTeachers = academic.teachers.length;
    final totalStudents = academic.students.length;
    final totalBatches = academic.batches.length;
    final todayClasses = academic.classes.where((c) => c.isScheduledFor(DateTime.now())).toList()
      ..sort(ClassModel.compareByStartTime);
    final sortedClasses = List<ClassModel>.from(academic.classes)
      ..sort(ClassModel.compareByStartTime);

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(screenWidth);
    final pagePad = ResponsiveUtils.pagePadding(screenWidth);

    final content = SingleChildScrollView(
        padding: EdgeInsets.all(pagePad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome Hero Header with Background Calligraphy Pattern Image
            Container(
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              padding: EdgeInsets.all(isMobile ? 18 : 28),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF17381D),
                    Color(0xFF1D4225),
                    Color(0xFF112F1C),
                  ],
                ),
                image: const DecorationImage(
                  image: AssetImage('assets/images/download (8).png'),
                  fit: BoxFit.cover,
                  opacity: 0.16,
                  colorFilter: ColorFilter.mode(
                    Colors.white,
                    BlendMode.srcIn,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF112F1C).withValues(alpha: 0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
                border: Border.all(
                  color: const Color(0xFF286B41).withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const AppLogo(
                                height: 36,
                                variant: LogoVariant.iconOnly,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'AL FATAH\nINTEGRATED DARS',
                                    style: GoogleFonts.outfit(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      height: 1.15,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Masjidul Fatah, Pulamanthole',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFFEBF2D6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.adminMarks),
                                icon: const Icon(Icons.grade_rounded, size: 16),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Student Marks',
                                    maxLines: 1,
                                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppTheme.primary,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  elevation: 2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => Navigator.pushNamed(context, AppRoutes.adminDailyReport),
                                icon: const Icon(Icons.assignment_turned_in_rounded, size: 16),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Daily Report',
                                    maxLines: 1,
                                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(alpha: 0.92),
                                    foregroundColor: AppTheme.primary,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                    elevation: 2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => Navigator.pushNamed(context, AppRoutes.adminProjects),
                                  icon: const Icon(Icons.work_outline_rounded, size: 16),
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'Projects',
                                      maxLines: 1,
                                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                                    ),
                                    elevation: 0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => BannerManagementDialog.show(context),
                                  icon: const Icon(Icons.video_collection_rounded, size: 16),
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'Banner Media',
                                      maxLines: 1,
                                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                                    ),
                                    elevation: 0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const AppLogo(
                            height: 48,
                            variant: LogoVariant.iconOnly,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AL FATAH\nINTEGRATED DARS',
                                style: GoogleFonts.outfit(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  height: 1.15,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Masjidul Fatah, Pulamanthole',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFFEBF2D6),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.end,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.adminMarks),
                              icon: const Icon(Icons.grade_rounded, size: 16),
                              label: const Text('Student Marks'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppTheme.primary,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                elevation: 2,
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.pushNamed(context, AppRoutes.adminDailyReport),
                              icon: const Icon(Icons.assignment_turned_in_rounded, size: 16),
                              label: const Text('Daily Report'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white.withValues(alpha: 0.92),
                                foregroundColor: AppTheme.primary,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                elevation: 2,
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.pushNamed(context, AppRoutes.adminProjects),
                              icon: const Icon(Icons.work_outline_rounded, size: 16),
                              label: const Text('Projects'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white.withValues(alpha: 0.16),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                                ),
                                elevation: 0,
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => BannerManagementDialog.show(context),
                              icon: const Icon(Icons.video_collection_rounded, size: 16),
                              label: const Text('Banner Media'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white.withValues(alpha: 0.16),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 20),

            // Summary Stat Cards Grid
            LayoutBuilder(
              builder: (context, constraints) {
                final crossAxisCount = constraints.maxWidth > 1200
                    ? 5
                    : constraints.maxWidth > 850
                        ? 3
                        : constraints.maxWidth > 550
                            ? 2
                            : 1;
                final aspectRatio = constraints.maxWidth < 550 ? 2.6 : 2.3;
                return GridView.count(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: aspectRatio,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    StatCard(
                      title: 'Total Teachers',
                      value: totalTeachers.toString(),
                      icon: Icons.person_search_rounded,
                      iconColor: AppTheme.primary,
                      subtitle: 'Active Faculty Staff',
                      onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.adminTeachers),
                    ),
                    StatCard(
                      title: 'Total Students',
                      value: totalStudents.toString(),
                      icon: Icons.school_rounded,
                      iconColor: AppTheme.secondary,
                      subtitle: 'Enrolled in Batches',
                      onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.adminStudents),
                    ),
                    StatCard(
                      title: 'Active Batches',
                      value: totalBatches.toString(),
                      icon: Icons.auto_awesome_motion_rounded,
                      iconColor: AppTheme.accent,
                      subtitle: 'Academic Batches',
                      onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.adminBatches),
                    ),
                    StatCard(
                      title: "Today's Classes",
                      value: todayClasses.length.toString(),
                      icon: Icons.calendar_month_rounded,
                      iconColor: AppTheme.warning,
                      subtitle: "Total Scheduled: ${academic.classes.length}",
                      onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.adminClasses),
                    ),
                    StatCard(
                      title: 'Student Marks',
                      value: '${markProv.allMarks.length}',
                      icon: Icons.grade_rounded,
                      iconColor: const Color(0xFF8B5CF6),
                      subtitle: 'Recorded Exam Scores',
                      onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.adminMarks),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),

            // Two Column / Responsive Stacked Section: Recent Scheduled Classes + Today's Attendance & Marks Overview
            LayoutBuilder(
              builder: (context, constraints) {
                final isStacked = constraints.maxWidth < 900;

                final scheduledClassesCard = Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            Text(
                              'Scheduled Classes (${academic.classes.length})',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.adminClasses),
                              child: Text('View & Schedule Classes', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.primary)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        sortedClasses.isEmpty
                            ? _buildEmptyState('No classes scheduled yet. Click "Schedule Class" to add one.')
                            : ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: sortedClasses.length > 5 ? 5 : sortedClasses.length,
                                separatorBuilder: (_, __) => const Divider(color: AppTheme.borderLight),
                                itemBuilder: (context, index) {
                                  final cls = sortedClasses[index];
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryTint,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Icons.class_rounded, color: AppTheme.primary, size: 20),
                                    ),
                                    title: Text(
                                      cls.className,
                                      style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                                    ),
                                    subtitle: Text(
                                      'Teacher: ${cls.teacherName} • Batch: ${cls.batchName} (${cls.batchNumber})\n${cls.startTime} - ${cls.endTime}',
                                      style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                    ),
                                  );
                                },
                              ),
                      ],
                    ),
                  ),
                );

                final rightActivityColumn = Column(
                  children: [
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: AppTheme.borderLight),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Attendance Overview',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            attendanceProv.allAttendance.isEmpty
                                ? _buildEmptyState('No attendance recorded yet.')
                                : Column(
                                    children: [
                                      _buildSummaryRow('Total Records', '${attendanceProv.allAttendance.length}'),
                                      _buildSummaryRow(
                                        'Present',
                                        '${attendanceProv.allAttendance.where((a) => a.isPresent).length}',
                                        color: AppTheme.success,
                                      ),
                                      _buildSummaryRow(
                                        'Absent',
                                        '${attendanceProv.allAttendance.where((a) => !a.isPresent).length}',
                                        color: AppTheme.danger,
                                      ),
                                      const SizedBox(height: 16),
                                      ElevatedButton(
                                        onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.adminAttendance),
                                        style: ElevatedButton.styleFrom(
                                          minimumSize: const Size(double.infinity, 44),
                                        ),
                                        child: const Text('Open Attendance Inspector'),
                                      ),
                                    ],
                                  ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Marks & Assessment Overview Card
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: AppTheme.borderLight),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Student Marks',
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
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryTint,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${markProv.allMarks.length} records',
                                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Inspect and audit student marks, grades, and exam scores across all active classes.',
                              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.adminMarks),
                              icon: const Icon(Icons.grade_rounded, size: 18),
                              label: const Text('Open Mark Management'),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 44),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );

                if (isStacked) {
                  return Column(
                    children: [
                      scheduledClassesCard,
                      const SizedBox(height: 20),
                      rightActivityColumn,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: scheduledClassesCard),
                    const SizedBox(width: 20),
                    Expanded(flex: 2, child: rightActivityColumn),
                  ],
                );
              },
            ),
          ],
        ),
      );

    if (embedded) return content;

    return AdminShellScreen(
      title: 'Admin Dashboard',
      activeRoute: AppRoutes.adminDashboard,
      child: content,
    );
  }

  Widget _buildSummaryRow(String label, String value, {Color color = AppTheme.textPrimary}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary)),
          Text(value, style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String msg) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          msg,
          style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 13),
        ),
      ),
    );
  }
}
