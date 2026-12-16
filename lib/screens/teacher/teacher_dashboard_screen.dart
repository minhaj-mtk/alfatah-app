import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'teacher_attendance_screen.dart';
import 'teacher_marks_screen.dart';
import 'widgets/teacher_header_bar.dart';
import 'widgets/teacher_hero_banner.dart';
import 'widgets/teacher_performance_overview.dart';
import 'widgets/teacher_schedule_list.dart';
import 'widgets/teacher_glass_bottom_nav_bar.dart';
import '../../providers/auth_provider.dart';
import '../../providers/academic_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/mark_provider.dart';
import '../../models/class_model.dart';
import '../../models/teacher_model.dart';
import '../../core/route_guard.dart';
import '../../widgets/campus_events_section.dart';

class TeacherDashboardScreen extends StatelessWidget {
  final bool embedded;
  final Function(int)? onNavigateTab;

  const TeacherDashboardScreen({

    
    super.key,
    this.embedded = false,
    this.onNavigateTab,
  });

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final academic = Provider.of<AcademicProvider>(context);
    final attendanceProv = Provider.of<AttendanceProvider>(context);
    final markProv = Provider.of<MarkProvider>(context);
    final user = authProvider.currentUser;

    final now = DateTime.now();
    final isAdmin = user?.isAdmin ?? false;
    final userLower = user?.name.toLowerCase().trim() ?? '';
    final userUsername = (user?.username ?? '').toLowerCase().trim();

    // ─── 1. RESOLVE TEACHER PROFILE ──────────────────────────────────────────
    final teacherProfile = academic.teachers.firstWhere(
      (t) =>
          t.authUid == user?.uid ||
          t.teacherId == user?.uid ||
          (userUsername.isNotEmpty && t.username.toLowerCase() == userUsername) ||
          (userLower.isNotEmpty && t.name.toLowerCase().trim() == userLower) ||
          (user?.email != null && t.email.toLowerCase() == user!.email.toLowerCase()),
      orElse: () => TeacherModel(
        teacherId: user?.uid ?? '',
        name: user?.name ?? (isAdmin ? 'Administrator' : 'Teacher'),
        email: user?.email ?? '',
        phone: '',
        authUid: user?.uid ?? '',
        status: 'active',
        createdAt: DateTime.now(),
      ),
    );

    // Resolve display name (never prepend "Ustadh" to an Admin account)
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

    final teacherId = teacherProfile.teacherId;

    // ─── 2. RESOLVE LIVE FIRESTORE CLASSES & TODAY'S SCHEDULE ────────────────
    final relevantClasses = ClassModel.classesForUser(
      allClasses: academic.classes,
      isAdmin: isAdmin,
      userUid: user?.uid,
      userName: user?.name,
      teacherProfileId: teacherProfile.teacherId,
      teacherProfileAuthUid: teacherProfile.authUid,
      teacherProfileName: teacherProfile.name,
    );

    final todayClasses = relevantClasses
        .where((c) => c.isScheduledFor(now))
        .toList()
      ..sort(ClassModel.compareByStartTime);

    // ─── 3. RESOLVE DYNAMIC FIRESTORE METRICS ────────────────────────────────
    final assignedBatchKeys = relevantClasses
        .map((c) => c.batchId.trim().isNotEmpty ? c.batchId.trim() : c.batchName.trim())
        .where((id) => id.isNotEmpty)
        .toSet();
    final relevantClassIds = relevantClasses.map((c) => c.classId).toList();
    final rawAttendance = attendanceProv.getTeacherAttendancePercentage(
      relevantClassIds,
      isAdmin ? '' : teacherId,
    );
    final teacherMarkCount = isAdmin
        ? markProv.allMarks.length
        : markProv.allMarks.where((m) {
            return relevantClassIds.contains(m.classId) ||
                (userLower.isNotEmpty &&
                    m.updatedBy.toLowerCase().trim() == userLower);
          }).length;

    final todayCount = todayClasses.length;
    final totalCount = relevantClasses.length;
    final marksCount = teacherMarkCount;
    final batchesCount = assignedBatchKeys.length;

    final displayAttendanceRate = rawAttendance.isNotEmpty ? rawAttendance : '0%';

    double attendanceProgress = 0.0;
    final cleanedRate = displayAttendanceRate.replaceAll('%', '').trim();
    final parsedRate = double.tryParse(cleanedRate);
    if (parsedRate != null && parsedRate > 0) {
      attendanceProgress = (parsedRate / 100).clamp(0.0, 1.0);
    }

    void goToTabOrRoute(int tabIndex, String route) {
      if (onNavigateTab != null) {
        onNavigateTab!(tabIndex);
      } else {
        Navigator.pushReplacementNamed(context, route);
      }
    }

    // ─── 4. DASHBOARD BODY WIDGET ────────────────────────────────────────────
    final screenWidth = MediaQuery.of(context).size.width;
    final hPad = screenWidth < 380 ? 12.0 : 16.0;

    final dashboardBody = SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(left: hPad, right: hPad, top: 12, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section 3: Hero Welcome Banner (Noorani Emerald Card)
          TeacherHeroBanner(
            teacherName: teacherDisplayName,
            todayClassesCount: todayCount,
            onDailyReportTap: () => Navigator.pushNamed(
              context,
              isAdmin ? AppRoutes.adminDailyReport : AppRoutes.teacherDailyReport,
            ),
            onProjectsTap: () => Navigator.pushNamed(
              context,
              isAdmin ? AppRoutes.adminProjects : AppRoutes.teacherProjects,
            ),
            onClassesTap: () => goToTabOrRoute(1, AppRoutes.teacherClasses),
          ),

          const SizedBox(height: 16),

          // Section 4: Performance Overview (2x2 Grid + Overall Attendance)
          TeacherPerformanceOverview(
            todayClassesCount: todayCount,
            totalClassesCount: totalCount,
            marksRecordedCount: marksCount,
            batchesCount: batchesCount,
            attendanceRate: displayAttendanceRate,
            attendanceProgressValue: attendanceProgress,
            onTodayClassesTap: () => goToTabOrRoute(1, AppRoutes.teacherClasses),
            onTotalClassesTap: () => goToTabOrRoute(1, AppRoutes.teacherClasses),
            onMarksTap: () => goToTabOrRoute(2, AppRoutes.teacherMarks),
            onBatchesTap: () => Navigator.pushNamed(context, AppRoutes.teacherBatches),
            onAttendanceTap: () {
              final targetClass = todayClasses.isNotEmpty
                  ? todayClasses.first
                  : (relevantClasses.isNotEmpty ? relevantClasses.first : null);
              if (targetClass != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => TeacherAttendanceScreen(classModel: targetClass),
                  ),
                );
              } else {
                goToTabOrRoute(1, AppRoutes.teacherClasses);
              }
            },
            onViewAnalyticsTap: () => goToTabOrRoute(1, AppRoutes.teacherClasses),
          ),

          const SizedBox(height: 18),

          // Section 5: Today's Schedule Card Stack
          TeacherScheduleList(
            classes: todayClasses,
            onMarksTap: (cls) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => TeacherMarksScreen(
                    initialClass: cls,
                    isAdminMode: isAdmin,
                  ),
                ),
              );
            },
            onAttendanceTap: (cls) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => TeacherAttendanceScreen(classModel: cls),
                ),
              );
            },
            onViewTimetable: () => goToTabOrRoute(1, AppRoutes.teacherClasses),
          ),
          const SizedBox(height: 20),
          const CampusEventsSection(padding: EdgeInsets.zero),
        ],
      ),
    );

    if (embedded) return dashboardBody;

    // ─── 5. STANDALONE SCAFFOLD (DIRECT DOCKED BOTTOM BAR) ───────────────────
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F2),
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TeacherHeaderBar(
              title: 'Teacher Dashboard',
              photoUrl: teacherProfile.photoUrl,
            ),
            Expanded(child: dashboardBody),
          ],
        ),
      ),
      bottomNavigationBar: TeacherGlassBottomNavBar(
        currentIndex: 0,
        onTap: (index) {
          switch (index) {
            case 0:
              break;
            case 1:
              Navigator.pushReplacementNamed(context, AppRoutes.teacherClasses);
              break;
            case 2:
              Navigator.pushReplacementNamed(context, AppRoutes.teacherMarks);
              break;
            case 3:
              Navigator.pushReplacementNamed(context, AppRoutes.teacherStudents);
              break;
          }
        },
      ),
    );
  }
}
