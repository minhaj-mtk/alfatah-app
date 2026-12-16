import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/route_guard.dart';
import '../../models/student_model.dart';
import '../../models/attendance_model.dart';
import '../../models/class_model.dart';
import '../../models/mark_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/academic_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/mark_service.dart';
import '../../services/app_update_service.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/grade_badge.dart';
import '../../widgets/student_avatar.dart';
import '../../widgets/campus_events_section.dart';
import '../../widgets/public_home_icon_button.dart';
import '../../widgets/student_activity_report_card.dart';
import '../../widgets/student_progress_report_sheet.dart';
import '../../widgets/student_projects_section.dart';
import '../../widgets/attendance_record_actions.dart';
import '../public/public_home_screen.dart';

class StudentDashboardScreen extends StatefulWidget {
  final StudentModel? student;
  const StudentDashboardScreen({super.key, this.student});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FirestoreService _firestoreService = FirestoreService();
  final MarkService _markService = MarkService();
  String _selectedAttendanceFilter = 'All Time';
  DateTimeRange? _attendanceCustomRange;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateService.checkForUpdateIfNeeded(context);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  DateTimeRange? _getAttendanceDateRange() {
    final now = DateTime.now();
    switch (_selectedAttendanceFilter) {
      case 'Today':
        final start = DateTime(now.year, now.month, now.day, 0, 0, 0);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'This Week':
        // Monday to Sunday of the current week
        final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
        final sunday = monday.add(const Duration(days: 6));
        final start = DateTime(monday.year, monday.month, monday.day, 0, 0, 0);
        final end = DateTime(sunday.year, sunday.month, sunday.day, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'This Month':
        // 1st of the current month to today
        final start = DateTime(now.year, now.month, 1, 0, 0, 0);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'Custom Date / Range':
        if (_attendanceCustomRange != null) {
          final start = DateTime(
            _attendanceCustomRange!.start.year,
            _attendanceCustomRange!.start.month,
            _attendanceCustomRange!.start.day,
            0,
            0,
            0,
          );
          final end = DateTime(
            _attendanceCustomRange!.end.year,
            _attendanceCustomRange!.end.month,
            _attendanceCustomRange!.end.day,
            23,
            59,
            59,
            999,
          );
          return DateTimeRange(start: start, end: end);
        }
        return null;
      case 'All Time':
      default:
        return null;
    }
  }

  bool _matchesAttendanceFilter(AttendanceModel record, DateTimeRange? range) {
    if (range == null) return true;

    DateTime? recordDate;
    if (record.date.isNotEmpty) {
      recordDate = DateTime.tryParse(record.date);
    }
    recordDate ??= record.markedAt;

    final checkDate = DateTime(recordDate.year, recordDate.month, recordDate.day);
    final startDate = DateTime(range.start.year, range.start.month, range.start.day);
    final endDate = DateTime(range.end.year, range.end.month, range.end.day);

    return (checkDate.isAtSameMomentAs(startDate) || checkDate.isAfter(startDate)) &&
        (checkDate.isAtSameMomentAs(endDate) || checkDate.isBefore(endDate));
  }

  Future<void> _onAttendanceFilterChanged(String? val) async {
    if (val == null) return;
    if (val == 'Custom Date / Range') {
      final now = DateTime.now();
      final initial = _attendanceCustomRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          );
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035),
        initialDateRange: initial,
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: AppTheme.primary,
                onPrimary: Colors.white,
                onSurface: AppTheme.textPrimary,
              ),
            ),
            child: child!,
          );
        },
      );
      if (picked != null) {
        setState(() {
          _selectedAttendanceFilter = 'Custom Date / Range';
          _attendanceCustomRange = picked;
        });
      }
    } else {
      setState(() {
        _selectedAttendanceFilter = val;
      });
    }
  }

  String _formatAttendanceShortDate(DateTime date) {
    return DateFormat('MMM d').format(date);
  }

  Widget _buildAttendanceFilterDropdown({required bool isMobile}) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.calendar_month_rounded, size: 16, color: AppTheme.primary),
          const SizedBox(width: 6),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedAttendanceFilter,
              dropdownColor: Colors.white,
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.primary, size: 18),
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
              onChanged: (val) => _onAttendanceFilterChanged(val),
              items: [
                const DropdownMenuItem(value: 'All Time', child: Text('All Time')),
                const DropdownMenuItem(value: 'Today', child: Text('Today')),
                const DropdownMenuItem(value: 'This Week', child: Text('This Week')),
                const DropdownMenuItem(value: 'This Month', child: Text('This Month')),
                DropdownMenuItem(
                  value: 'Custom Date / Range',
                  child: Text(
                    _attendanceCustomRange != null && _selectedAttendanceFilter == 'Custom Date / Range'
                        ? 'Custom: ${_formatAttendanceShortDate(_attendanceCustomRange!.start)} - ${_formatAttendanceShortDate(_attendanceCustomRange!.end)}'
                        : 'Custom Date / Range',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _handleSignOut() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Sign Out',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
        ),
        content: Text(
          'Are you sure you want to sign out of the student portal?',
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final authProvider = Provider.of<AuthProvider>(context, listen: false);
              if (mounted) {
                Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (route) => false);
              }
              await authProvider.logout();
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final academic = Provider.of<AcademicProvider>(context);

    // Resolve student profile from widget arg or auth state or academic students
    StudentModel? currentStudent = widget.student ?? authProvider.currentStudent;
    if (currentStudent == null && authProvider.currentUser?.studentId != null) {
      final sId = authProvider.currentUser!.studentId;
      try {
        currentStudent = academic.students.firstWhere((s) => s.studentId == sId);
      } catch (_) {}
    }

    if (currentStudent == null) {
      return Scaffold(
        backgroundColor: AppTheme.bgLight,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SpinKitFadingCircle(color: AppTheme.primary, size: 40),
              const SizedBox(height: 16),
              Text(
                'Loading Student Profile...',
                style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 20),
              TextButton.icon(
                onPressed: _handleSignOut,
                icon: const Icon(Icons.logout, size: 16),
                label: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      );
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;
    final isNarrowMobile = screenWidth < 390;
    final enrolledClasses = academic.classes
        .where((c) => c.batchId == currentStudent!.batchId)
        .toList()
      ..sort(ClassModel.compareByStartTime);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(72),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: AppTheme.borderLight.withValues(alpha: 0.8))),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: EdgeInsets.symmetric(horizontal: isNarrowMobile ? 12 : (isMobile ? 16 : 28)),
          alignment: Alignment.center,
          child: SafeArea(
            child: Row(
              children: [
                // Institution Emblem & App Title
                Container(
                  padding: EdgeInsets.all(isNarrowMobile ? 5 : 6),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                  ),
                  child: AppLogo(height: isNarrowMobile ? 28 : 32, variant: LogoVariant.iconOnly),
                ),
                SizedBox(width: isNarrowMobile ? 9 : 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              AppConstants.appName,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                          if (MediaQuery.of(context).size.width >= 380) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryTint,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                'STUDENT PORTAL',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        'Student Academic & Performance Console',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),

                // Go to Public Landing Page Button
                PublicHomeIconButton(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PublicHomeScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),

                // Sign Out Button
                isMobile
                    ? IconButton(
                        onPressed: _handleSignOut,
                        tooltip: 'Sign Out',
                        style: IconButton.styleFrom(
                          side: BorderSide(color: AppTheme.danger.withValues(alpha: 0.3)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.all(8),
                          minimumSize: const Size(38, 38),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 18, color: AppTheme.danger),
                      )
                    : OutlinedButton.icon(
                        onPressed: _handleSignOut,
                        icon: const Icon(Icons.logout_rounded, size: 16, color: AppTheme.danger),
                        label: Text(
                          'Sign Out',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.danger,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppTheme.danger.withValues(alpha: 0.3)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isNarrowMobile ? 12 : (isMobile ? 16 : 24)),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Welcome & Student Identity Hero Banner
                _buildStudentHeroCard(currentStudent, isMobile),
                const SizedBox(height: 20),

                // Real-time Overview KPIs (Attendance, Subjects, Marks summary)
                _buildRealtimeKPIStrip(currentStudent, enrolledClasses, isMobile),
                const SizedBox(height: 20),

                // Campus Events & Fest Showcase
                const CampusEventsSection(padding: EdgeInsets.zero),
                const SizedBox(height: 24),

                // Modern Navigation Segmented Tab Bar
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.borderLight),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicatorColor: AppTheme.primary,
                    indicatorWeight: 3,
                    labelColor: AppTheme.primary,
                    unselectedLabelColor: AppTheme.textSecondary,
                    labelStyle: GoogleFonts.inter(fontSize: isMobile ? 12 : 14, fontWeight: FontWeight.bold),
                    unselectedLabelStyle: GoogleFonts.inter(fontSize: isMobile ? 12 : 14, fontWeight: FontWeight.w500),
                    isScrollable: isMobile || screenWidth < 960,
                    tabs: const [
                      Tab(
                        icon: Icon(Icons.fact_check_outlined, size: 18),
                        text: 'My Attendance',
                      ),
                      Tab(
                        icon: Icon(Icons.assignment_turned_in_outlined, size: 18),
                        text: 'Activity & Sulook',
                      ),
                      Tab(
                        icon: Icon(Icons.work_outline_rounded, size: 18),
                        text: 'Projects & Tasks',
                      ),
                      Tab(
                        icon: Icon(Icons.menu_book_rounded, size: 18),
                        text: 'Enrolled Subjects',
                      ),
                      Tab(
                        icon: Icon(Icons.assessment_outlined, size: 18),
                        text: 'Published Marks',
                      ),
                      Tab(
                        icon: Icon(Icons.badge_outlined, size: 18),
                        text: 'Student ID & Profile',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Tab Content View
                SizedBox(
                  height: isMobile
                      ? (MediaQuery.of(context).size.height * 0.72).clamp(540.0, 680.0)
                      : 680,
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Tab 0: Attendance
                      _buildAttendanceTab(currentStudent, academic, isMobile),

                      // Tab 1: Activity & Sulook Report (Daily + Monthly Summary %)
                      SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 16),
                        child: StudentActivityReportCard(
                          studentId: currentStudent.studentId,
                          studentName: currentStudent.name,
                        ),
                      ),

                      // Tab 2: Projects & Assignments
                      SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 16),
                        child: StudentProjectsSection(
                          studentId: currentStudent.studentId,
                          studentName: currentStudent.name,
                          student: currentStudent,
                          allowStudentSubmission: true,
                        ),
                      ),

                      // Tab 3: Enrolled Subjects & Timetable
                      _buildSubjectsTab(currentStudent, enrolledClasses, isMobile),

                      // Tab 3: Marks & Results
                      _buildMarksTab(currentStudent, isMobile),

                      // Tab 4: Student ID Card & Profile
                      _buildProfileTab(currentStudent, isMobile),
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

  // ==================== 1. HERO PROFILE CARD ====================
  Widget _buildStudentHeroCard(StudentModel student, bool isMobile) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 20 : 28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2D5A27), // Olive-green theme
            Color(0xFF1E3F1A),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D5A27).withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: StudentAvatar(
                  photoUrl: student.photoUrl,
                  name: student.name,
                  radius: isMobile ? 26 : 34,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  textColor: Colors.white,
                  showInitialsFallback: true,
                ),
              ),
              SizedBox(width: isMobile ? 12 : 16),

              // Name & Greeting
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Assalamu Alaikum,',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: Colors.white.withValues(alpha: 0.8),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (isMobile) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF6EE7B7)),
                                const SizedBox(width: 4),
                                Text(
                                  student.status.toUpperCase(),
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      student.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: isMobile ? 19 : 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      student.batchName.isNotEmpty ? student.batchName : 'General Student',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),

              if (!isMobile) ...[
                const SizedBox(width: 12),
                // Status Pill (desktop / tablet)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF6EE7B7)),
                      const SizedBox(width: 6),
                      Text(
                        student.status.toUpperCase(),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 16),

          // Detail Badges
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildHeroBadge(
                Icons.tag_rounded,
                'Roll No: ${student.rollNumber.isNotEmpty ? student.rollNumber : "-"}',
              ),
              if (student.registerNumber.isNotEmpty)
                _buildHeroBadge(
                  Icons.assignment_ind_rounded,
                  'Admission: ${student.registerNumber}',
                ),
              if (student.dob != null)
                _buildHeroBadge(
                  Icons.cake_outlined,
                  'DOB: ${student.dobFormatted}',
                ),
              if (student.place.isNotEmpty)
                _buildHeroBadge(
                  Icons.location_on_outlined,
                  student.place,
                ),
            ],
          ),
          const SizedBox(height: 16),
          DownloadProgressReportButton(
            student: student,
            onDarkBackground: true,
            fullWidth: isMobile,
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBadge(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white70),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== 2. REALTIME KPI STRIP ====================
  Widget _buildRealtimeKPIStrip(StudentModel student, List<ClassModel> enrolledClasses, bool isMobile) {
    return StreamBuilder<List<AttendanceModel>>(
      stream: _firestoreService.getStudentAttendanceStream(student.studentId),
      builder: (context, attSnap) {
        return StreamBuilder<List<MarkModel>>(
          stream: _markService.getStudentMarksStream(student.studentId),
          builder: (context, markSnap) {
            final attRecords = attSnap.data ?? [];
            final totalAttSessions = attRecords.length;
            final presentCount = attRecords.where((a) => a.isPresent).length;
            final attPercentage = totalAttSessions > 0
                ? ((presentCount / totalAttSessions) * 100).toStringAsFixed(1)
                : '100.0';

            final marksList = markSnap.data ?? [];
            final examCount = marksList.length;
            final internalAvg = MarkModel.calculateInternalAveragePercent(marksList);
            final avgScoreDisplay =
                internalAvg != null ? '${internalAvg.toStringAsFixed(1)}%' : 'N/A';

            return LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final crossCount = isMobile ? (width < 500 ? 2 : 3) : 4;
                final double kpiRatio = width < 360 ? 1.05 : (width < 420 ? 1.12 : (isMobile ? 1.32 : 1.7));

                return GridView.count(
                  crossAxisCount: crossCount,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: width < 400 ? 10 : 14,
                  mainAxisSpacing: width < 400 ? 10 : 14,
                  childAspectRatio: kpiRatio,
                  children: [
                    _buildKPICard(
                      title: 'Attendance Rate',
                      value: '$attPercentage%',
                      subtitle: '$presentCount of $totalAttSessions attended',
                      icon: Icons.fact_check_rounded,
                      iconColor: const Color(0xFF10B981),
                      iconBg: const Color(0xFFD1FAE5),
                    ),
                    _buildKPICard(
                      title: 'Enrolled Subjects',
                      value: '${enrolledClasses.length}',
                      subtitle: 'Active curriculum',
                      icon: Icons.auto_stories_rounded,
                      iconColor: const Color(0xFF3B82F6),
                      iconBg: const Color(0xFFDBEAFE),
                    ),
                    _buildKPICard(
                      title: 'Published Results',
                      value: '$examCount',
                      subtitle: 'Evaluated exams',
                      icon: Icons.workspace_premium_rounded,
                      iconColor: const Color(0xFFF59E0B),
                      iconBg: const Color(0xFFFEF3C7),
                    ),
                    _buildKPICard(
                      title: 'Average Score',
                      value: avgScoreDisplay,
                      subtitle: 'Internal exam average',
                      icon: Icons.military_tech_rounded,
                      iconColor: AppTheme.primary,
                      iconBg: AppTheme.primaryTint,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildKPICard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
                child: Icon(icon, size: 16, color: iconColor),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 1: ATTENDANCE ====================
  Widget _buildAttendanceTab(StudentModel student, AcademicProvider academic, bool isMobile) {
    return StreamBuilder<List<AttendanceModel>>(
      stream: _firestoreService.getStudentAttendanceStream(student.studentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: SpinKitFadingCircle(color: AppTheme.primary, size: 40));
        }

        final allRecords = snapshot.data ?? [];
        if (allRecords.isEmpty) {
          return _buildEmptyState(
            icon: Icons.calendar_month_outlined,
            title: 'No Attendance Records Yet',
            message: 'Your attendance entries will appear here once marked by your teachers.',
          );
        }

        // Apply active date/period filter
        final dateRange = _getAttendanceDateRange();
        final filteredRecords = allRecords.where((r) => _matchesAttendanceFilter(r, dateRange)).toList();

        // Sort descending by date, then markedAt
        filteredRecords.sort((a, b) {
          final dateCompare = b.date.compareTo(a.date);
          if (dateCompare != 0) return dateCompare;
          return b.markedAt.compareTo(a.markedAt);
        });

        // Real-Time Stats Recalculation
        final total = filteredRecords.length;
        final present = filteredRecords.where((r) => r.isPresent).length;
        final absent = total - present;
        final rate = total > 0 ? ((present / total) * 100).toStringAsFixed(1) : '0.0';

        return Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Attendance Summary Banner with dynamically recalculated stats
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: isMobile
                      ? Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: _buildAttSummaryItem('Total Marked', '$total', Colors.grey.shade700)),
                                Container(width: 1, height: 28, color: AppTheme.borderLight),
                                Expanded(child: _buildAttSummaryItem('Present', '$present', const Color(0xFF10B981))),
                              ],
                            ),
                            const Divider(height: 16, color: AppTheme.borderLight),
                            Row(
                              children: [
                                Expanded(child: _buildAttSummaryItem('Absent', '$absent', AppTheme.danger)),
                                Container(width: 1, height: 28, color: AppTheme.borderLight),
                                Expanded(child: _buildAttSummaryItem('Attendance %', '$rate%', AppTheme.primary)),
                              ],
                            ),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildAttSummaryItem('Total Marked', '$total', Colors.grey.shade700),
                            Container(width: 1, height: 36, color: AppTheme.borderLight),
                            _buildAttSummaryItem('Present', '$present', const Color(0xFF10B981)),
                            Container(width: 1, height: 36, color: AppTheme.borderLight),
                            _buildAttSummaryItem('Absent', '$absent', AppTheme.danger),
                            Container(width: 1, height: 36, color: AppTheme.borderLight),
                            _buildAttSummaryItem('Attendance %', '$rate%', AppTheme.primary),
                          ],
                        ),
                ),
                const SizedBox(height: 18),

                // Section Header & Date Filter Dropdown
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 440;
                    if (isCompact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Recent Session Log',
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildAttendanceFilterDropdown(isMobile: isMobile),
                        ],
                      );
                    }
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'Recent Session Log',
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        _buildAttendanceFilterDropdown(isMobile: isMobile),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Table / List of records or empty state
                Expanded(
                  child: filteredRecords.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: const BoxDecoration(
                                    color: AppTheme.primaryTint,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.event_busy_rounded,
                                    size: 32,
                                    color: AppTheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No attendance sessions for $_selectedAttendanceFilter',
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Try selecting "All Time" or another date range to view past logs.',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: filteredRecords.length,
                          separatorBuilder: (_, __) => const Divider(height: 1, color: AppTheme.borderLight),
                          itemBuilder: (context, index) {
                            final item = filteredRecords[index];
                            final style = AttendanceRecordActions.styleForStatus(item.status);
                            final classTitle = _formatAttendanceClassTitle(item, academic, student);
                            final dateTimeSubtitle = _formatAttendanceDateTime(item);

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: style.bg,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  item.isPresent
                                      ? Icons.check_circle_rounded
                                      : (item.isLate
                                          ? Icons.schedule_rounded
                                          : (item.isMedical
                                              ? Icons.medical_services_outlined
                                              : Icons.cancel_rounded)),
                                  color: style.fg,
                                  size: 22,
                                ),
                              ),
                              title: Text(
                                classTitle,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AppTheme.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  item.remarks.isNotEmpty
                                      ? '$dateTimeSubtitle • ${item.remarks}'
                                      : dateTimeSubtitle,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              trailing: AttendanceRecordActions.buildStatusBadge(item.status),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatAttendanceClassTitle(
    AttendanceModel item,
    AcademicProvider academic,
    StudentModel student,
  ) {
    ClassModel? matchedClass;
    try {
      matchedClass = academic.classes.firstWhere((c) => c.classId == item.classId);
    } catch (_) {}

    if (matchedClass != null) {
      final subject = matchedClass.subject.trim();
      final className = matchedClass.className.trim();
      final batch = (matchedClass.batchName.isNotEmpty ? matchedClass.batchName : matchedClass.batchNumber).trim();

      final primary = subject.isNotEmpty ? subject : className;

      if (primary.isNotEmpty && batch.isNotEmpty && !primary.toLowerCase().contains(batch.toLowerCase())) {
        return '$primary - $batch';
      } else if (primary.isNotEmpty) {
        return primary;
      }
    }

    if (item.subjectName.isNotEmpty && item.batchNumber.isNotEmpty && !item.subjectName.toLowerCase().contains(item.batchNumber.toLowerCase())) {
      return '${item.subjectName} - ${item.batchNumber}';
    } else if (item.subjectName.isNotEmpty) {
      return item.subjectName;
    }

    if (item.className.isNotEmpty && item.batchNumber.isNotEmpty && !item.className.toLowerCase().contains(item.batchNumber.toLowerCase())) {
      return '${item.className} - ${item.batchNumber}';
    } else if (item.className.isNotEmpty) {
      return item.className;
    }

    if (student.batchName.isNotEmpty) {
      return 'Class Session • ${student.batchName}';
    }

    return 'Class Session';
  }

  String _formatAttendanceDateTime(AttendanceModel item) {
    String formattedDate = item.date;
    if (item.date.isNotEmpty) {
      final parsed = DateTime.tryParse(item.date);
      if (parsed != null) {
        formattedDate = DateFormat('dd MMM yyyy').format(parsed);
      }
    } else {
      formattedDate = DateFormat('dd MMM yyyy').format(item.markedAt);
    }

    final timeStr = (item.startTime.isNotEmpty && item.endTime.isNotEmpty)
        ? '${item.startTime} - ${item.endTime}'
        : (item.startTime.isNotEmpty ? item.startTime : item.endTime);

    if (timeStr.isNotEmpty) {
      return '$formattedDate • $timeStr';
    }
    return formattedDate;
  }

  Widget _buildAttSummaryItem(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary)),
      ],
    );
  }

  // ==================== TAB 2: ENROLLED SUBJECTS ====================
  Widget _buildSubjectsTab(StudentModel student, List<ClassModel> enrolledClasses, bool isMobile) {
    if (enrolledClasses.isEmpty) {
      return _buildEmptyState(
        icon: Icons.menu_book_rounded,
        title: 'No Classes Assigned Yet',
        message: 'Classes and subjects scheduled for your batch will appear here.',
      );
    }

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Text(
                  'Curriculum & Class Timetable',
                  style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${enrolledClasses.length} Active Subjects',
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.primary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.separated(
                itemCount: enrolledClasses.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final cls = enrolledClasses[index];
                  final subjectTitle = cls.subject.isNotEmpty ? cls.subject : cls.className;
                  final teacherText = cls.teacherName.isNotEmpty ? cls.teacherName : 'Assigned Faculty';
                  final timeText = cls.startTime.isNotEmpty ? '${cls.startTime} - ${cls.endTime}' : 'Flexible';

                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final useVerticalCard = constraints.maxWidth < 520;

                      final iconBox = Container(
                        padding: EdgeInsets.all(useVerticalCard ? 10 : 12),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.school_rounded,
                          color: AppTheme.primary,
                          size: useVerticalCard ? 22 : 24,
                        ),
                      );

                      final daysBadge = Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0E7FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          cls.dayDisplay,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF4338CA),
                          ),
                        ),
                      );

                      final timePill = Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time_rounded, size: 12, color: AppTheme.primary),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                timeText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );

                      return Container(
                        padding: EdgeInsets.all(useVerticalCard ? 14 : 16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: useVerticalCard
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Top Row: Icon + Expanded full-width Subject Name & Teacher Name
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      iconBox,
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              subjectTitle,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.outfit(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.textPrimary,
                                                height: 1.25,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                const Icon(Icons.person_outline_rounded, size: 13.5, color: AppTheme.textMuted),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    cls.room.isNotEmpty ? '$teacherText • ${cls.room}' : teacherText,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: GoogleFonts.inter(
                                                      fontSize: 12,
                                                      color: AppTheme.textSecondary,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  // Bottom Wrap: Days Pill Badge & Class Time
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      daysBadge,
                                      timePill,
                                    ],
                                  ),
                                ],
                              )
                            : Row(
                                children: [
                                  iconBox,
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          subjectTitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.outfit(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.person_outline_rounded, size: 14, color: AppTheme.textMuted),
                                                const SizedBox(width: 4),
                                                Flexible(
                                                  child: Text(
                                                    teacherText,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (cls.room.isNotEmpty)
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.room_outlined, size: 14, color: AppTheme.textMuted),
                                                  const SizedBox(width: 4),
                                                  Flexible(
                                                    child: Text(
                                                      cls.room,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      daysBadge,
                                      const SizedBox(height: 6),
                                      Text(
                                        timeText,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 3: PUBLISHED MARKS ====================
  Widget _buildMarksTab(StudentModel student, bool isMobile) {
    return StreamBuilder<List<MarkModel>>(
      stream: _markService.getStudentMarksStream(student.studentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: SpinKitFadingCircle(color: AppTheme.primary, size: 40));
        }

        final marks = snapshot.data ?? [];
        if (marks.isEmpty) {
          return _buildEmptyState(
            icon: Icons.assessment_outlined,
            title: 'No Published Results Yet',
            message: 'Your marks and grade reports will appear here once approved and entered by faculty.',
          );
        }

        return Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      'Published Examination Results',
                      style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${marks.length} Recorded Entries',
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: marks.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final m = marks[index];
                      final pct = m.overallPercentage;

                      // Dynamically resolve exam name with clean fallback
                      final String rawExam = m.examName.trim().isNotEmpty
                          ? m.examName.trim()
                          : (m.examinationName.trim().isNotEmpty
                              ? m.examinationName.trim()
                              : (m.examType.trim().isNotEmpty ? m.examType.trim() : ''));
                      final String displayExamName = rawExam.isNotEmpty ? rawExam : 'Examination Result';

                      // Dynamically resolve board/institution name
                      final String displayBoard = m.institutionName.trim().isNotEmpty
                          ? m.institutionName.trim()
                          : (m.boardName.trim().isNotEmpty
                              ? m.boardName.trim()
                              : (m.board.trim().isNotEmpty ? m.board.trim() : ''));

                      final String dateFormatted = DateFormat('dd MMM yyyy').format(m.examDate);
                      final bool isMultiSubject = m.subjects.isNotEmpty;
                      final bool isOverallMultiple = m.subject == 'Overall / Multiple' || m.isExternal;

                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header row: Examination Name, Board/Institution, Date, Grade Badge
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Dynamic Examination Name
                                      Text(
                                        displayExamName,
                                        style: GoogleFonts.outfit(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),

                                      // Subject name if single-subject assessment
                                      if (!isOverallMultiple && m.subject.isNotEmpty) ...[
                                        Text(
                                          'Subject: ${m.subject}',
                                          style: GoogleFonts.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.primary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                      ],

                                      // Board / Institution & Exam Date badges
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          if (displayBoard.isNotEmpty)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.amber.shade50,
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: Colors.amber.shade200),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.account_balance_rounded, size: 12, color: Colors.amber.shade900),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    displayBoard,
                                                    style: GoogleFonts.inter(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: Colors.amber.shade900,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.calendar_today_outlined, size: 12, color: AppTheme.textMuted),
                                              const SizedBox(width: 4),
                                              Text(
                                                dateFormatted,
                                                style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary),
                                              ),
                                            ],
                                          ),
                                          if (m.yearOfPassing.isNotEmpty)
                                            Text(
                                              '• Year: ${m.yearOfPassing}',
                                              style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    GradeBadge(grade: m.overallGrade.isNotEmpty ? m.overallGrade : m.grade),
                                    if (m.overallResult.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: m.overallResult == 'Passed'
                                              ? AppTheme.success.withValues(alpha: 0.12)
                                              : AppTheme.danger.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          m.overallResult,
                                          style: GoogleFonts.inter(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: m.overallResult == 'Passed' ? AppTheme.success : AppTheme.danger,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Score & Progress Bar
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Score: ${m.totalMarks.toStringAsFixed(m.totalMarks.truncateToDouble() == m.totalMarks ? 0 : 1)} / ${m.totalMaxMarks.toStringAsFixed(0)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${pct.toStringAsFixed(1)}%',
                                  style: GoogleFonts.outfit(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: (pct / 100).clamp(0.0, 1.0),
                                minHeight: 6,
                                backgroundColor: Colors.grey.shade200,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  pct >= 75
                                      ? const Color(0xFF10B981)
                                      : (pct >= 50 ? const Color(0xFFF59E0B) : AppTheme.danger),
                                ),
                              ),
                            ),

                            // Multi-Subject Breakdown (if exam has subjects recorded)
                            if (isMultiSubject) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppTheme.borderLight),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Subject Breakdown',
                                          style: GoogleFonts.inter(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.textMuted,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                        Text(
                                          '${m.subjects.length} Subjects',
                                          style: GoogleFonts.inter(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    const Divider(height: 1, color: AppTheme.borderLight),
                                    const SizedBox(height: 8),
                                    ...m.subjects.map((sub) {
                                      final subName = sub['name']?.toString() ?? (sub['subject']?.toString() ?? 'Subject');
                                      final subMarks = sub['marksObtained']?.toString() ?? '0';
                                      final subMax = sub['maxMarks']?.toString() ?? '100';
                                      final subGrade = sub['grade']?.toString() ?? '-';
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 4),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                subName,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.textPrimary),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '$subMarks / $subMax',
                                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.textSecondary),
                                            ),
                                            const SizedBox(width: 8),
                                            GradeBadge(grade: subGrade),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ],

                            if (m.remarks.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text(
                                'Remark: ${m.remarks}',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontStyle: FontStyle.italic,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==================== TAB 4: STUDENT ID & PROFILE ====================
  Widget _buildProfileTab(StudentModel student, bool isMobile) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 16 : 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Official Student Identification Card',
              style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              'Verified credentials issued by ${AppConstants.appFullName}',
              style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 20),

            // Realistic ID Card Visual Box
            Container(
              constraints: const BoxConstraints(maxWidth: 580),
              padding: EdgeInsets.all(isMobile ? 16 : 24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ID Header
                  Row(
                    children: [
                      const AppLogo(height: 36, variant: LogoVariant.iconOnly),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppConstants.englishName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                                letterSpacing: 1.0,
                              ),
                            ),
                            Text(
                              AppConstants.appSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'STUDENT ID',
                          style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.primary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: AppTheme.borderLight, height: 1),
                  const SizedBox(height: 18),

                  // Prominent ID Card Profile Photo & Headline
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppTheme.primary.withValues(alpha: 0.35), width: 2.5),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primary.withValues(alpha: 0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: StudentAvatar(
                          photoUrl: student.photoUrl,
                          name: student.name,
                          radius: 34,
                          showInitialsFallback: true,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student.name,
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Roll No: ${student.rollNumber} • ${student.batchName}',
                              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                            ),
                            if (student.registerNumber.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                'Reg: ${student.registerNumber}',
                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: AppTheme.borderLight, height: 1),
                  const SizedBox(height: 14),

                  // Fields List
                  _buildProfileRow('Student Full Name', student.name),
                  _buildProfileRow('Admission Number', student.registerNumber.isNotEmpty ? student.registerNumber : 'Pending'),
                  _buildProfileRow('Roll Number', student.rollNumber),
                  _buildProfileRow('Enrolled Batch', student.batchName),
                  _buildProfileRow('Date of Birth (DOB)', student.dobFormatted.isNotEmpty ? student.dobFormatted : 'Not Specified'),
                  if (student.place.isNotEmpty) _buildProfileRow('Place / City', student.place),
                  if (student.phone.isNotEmpty) _buildProfileRow('Contact Phone', student.phone),
                  if (student.email.isNotEmpty) _buildProfileRow('Email Address', student.email),
                  _buildProfileRow('Status', student.status.toUpperCase()),
                  const SizedBox(height: 18),
                  DownloadProgressReportButton(
                    student: student,
                    fullWidth: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 360) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: constraints.maxWidth < 460 ? 120 : 160,
                child: Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyState({required IconData icon, required String title, required String message}) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 54, color: Colors.grey.shade400),
              const SizedBox(height: 14),
              Text(title, style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
