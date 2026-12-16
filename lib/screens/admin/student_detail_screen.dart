import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart';
import '../../models/student_model.dart';
import '../../models/attendance_model.dart';
import '../../models/class_model.dart';
import '../../models/mark_model.dart';
import '../../services/firestore_service.dart';
import '../../services/mark_service.dart';
import '../../providers/academic_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/mark_provider.dart';
import '../teacher/teacher_marks_screen.dart';
import '../../widgets/grade_badge.dart';
import '../../widgets/student_avatar.dart';
import '../../widgets/student_activity_report_card.dart';
import '../../widgets/student_progress_report_sheet.dart';
import '../../widgets/student_projects_section.dart';

class StudentDetailScreen extends StatefulWidget {
  final StudentModel? student;
  final String? studentId;
  final String? batchId;
  final int initialTabIndex;

  const StudentDetailScreen({
    super.key,
    this.student,
    this.studentId,
    this.batchId,
    this.initialTabIndex = 0,
  });

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

/// Alias for StudentDetailScreen to satisfy requirements and routes
typedef StudentProfileScreen = StudentDetailScreen;

class _StudentDetailScreenState extends State<StudentDetailScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final MarkService _markService = MarkService();
  final FirestoreService _firestoreService = FirestoreService();

  String _selectedAttendanceFilter = 'All Time';
  DateTimeRange? _attendanceCustomRange;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 6,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 5),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openMarkEntry(StudentModel targetStudent, {String? examCategory}) {
    final markProv = Provider.of<MarkProvider>(context, listen: false);
    final isAdmin = Provider.of<AuthProvider>(context, listen: false).currentUser?.isAdmin ?? false;
    markProv.setEntryMode(MarkEntryMode.single);
    if (examCategory != null) {
      markProv.setExamCategory(examCategory);
    }
    markProv.selectSingleStudent(targetStudent);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherMarksScreen(
          isAdminMode: isAdmin,
          backButtonLabel: isAdmin ? 'Back to Student Profile' : null,
        ),
      ),
    );
  }

  DateTimeRange? _getAttendanceDateRange() {
    final now = DateTime.now();
    switch (_selectedAttendanceFilter) {
      case 'Today':
        final start = DateTime(now.year, now.month, now.day, 0, 0, 0);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'This Week':
        final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
        final sunday = monday.add(const Duration(days: 6));
        final start = DateTime(monday.year, monday.month, monday.day, 0, 0, 0);
        final end = DateTime(sunday.year, sunday.month, sunday.day, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'This Month':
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

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);

    // Resolve student model from widget or route arguments
    StudentModel? student = widget.student;
    if (student == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is StudentModel) {
        student = args;
      } else if (args is Map<String, dynamic> && args['student'] is StudentModel) {
        student = args['student'] as StudentModel;
      } else if (args is String || widget.studentId != null) {
        final id = widget.studentId ?? (args as String);
        try {
          student = academic.students.firstWhere((s) => s.studentId == id);
        } catch (_) {}
      }
    }

    if (student == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Student Profile')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 48, color: AppTheme.danger),
              const SizedBox(height: 12),
              Text(
                'No student selected.',
                style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back to Students'),
              ),
            ],
          ),
        ),
      );
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;
    final isSmall = screenWidth < 400;
    final useCompactActions = screenWidth < 600;
    final enrolledClasses = academic.classes
        .where((c) => c.batchId == student!.batchId)
        .toList()
      ..sort(ClassModel.compareByStartTime);

    return Scaffold(
      backgroundColor: AppTheme.bgLight,
      appBar: AppBar(
        title: Text(
          useCompactActions ? 'Student Profile' : 'Student Profile & Academic Records',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: isSmall ? 16 : 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          useCompactActions
              ? IconButton(
                  icon: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFF1D4314)),
                  tooltip: 'Download Full Progress Report (PDF)',
                  onPressed: () => StudentProgressReportSheet.show(
                    context,
                    student: student!,
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: OutlinedButton.icon(
                    onPressed: () => StudentProgressReportSheet.show(
                      context,
                      student: student!,
                    ),
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                    label: const Text('Progress PDF'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1D4314),
                      side: BorderSide(
                        color: const Color(0xFF1D4314).withValues(alpha: 0.4),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
          Padding(
            padding: EdgeInsets.only(right: useCompactActions ? 8.0 : 16.0),
            child: useCompactActions
                ? IconButton(
                    icon: const Icon(Icons.add_task_rounded, color: AppTheme.primary),
                    tooltip: 'Enter Marks',
                    onPressed: () => _openMarkEntry(student!),
                  )
                : ElevatedButton.icon(
                    onPressed: () => _openMarkEntry(student!),
                    icon: const Icon(Icons.add_task_rounded, size: 16),
                    label: const Text('Enter Marks'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Student Profile Header Card
                _buildStudentHeaderCard(student, isMobile),
                const SizedBox(height: 16),

                // Realtime KPIs (Attendance, Subjects, Published Marks, Average Score)
                _buildRealtimeKpiStrip(student, enrolledClasses, isMobile),
                const SizedBox(height: 20),

                // Navigation Tabs
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: isMobile || screenWidth < 960,
                    indicatorColor: AppTheme.primary,
                    indicatorWeight: 3,
                    labelColor: AppTheme.primary,
                    unselectedLabelColor: AppTheme.textSecondary,
                    labelStyle: GoogleFonts.inter(fontSize: isMobile ? 12 : 14, fontWeight: FontWeight.bold),
                    unselectedLabelStyle: GoogleFonts.inter(fontSize: isMobile ? 12 : 14, fontWeight: FontWeight.w500),
                    tabs: const [
                      Tab(
                        icon: Icon(Icons.fact_check_outlined, size: 18),
                        text: 'Attendance History',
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
                        text: 'Enrolled Batch & Subjects',
                      ),
                      Tab(
                        icon: Icon(Icons.assignment_outlined, size: 18),
                        text: 'Internal Examinations',
                      ),
                      Tab(
                        icon: Icon(Icons.workspace_premium_rounded, size: 18),
                        text: 'External Qualifications',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Tab Content Area
                SizedBox(
                  height: 650,
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Tab 0: Attendance History & Percentage
                      _buildAttendanceTab(student, isMobile),

                      // Tab 1: Activity & Sulook Report (Daily + Monthly Summary %)
                      SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: StudentActivityReportCard(
                          studentId: student.studentId,
                          studentName: student.name,
                        ),
                      ),

                      // Tab 2: Projects & Assignments
                      SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: StudentProjectsSection(
                          studentId: student.studentId,
                          studentName: student.name,
                          student: student,
                        ),
                      ),

                      // Tab 3: Enrolled Batch & Subjects
                      _buildSubjectsTab(student, enrolledClasses, isMobile),

                      // Tab 3: Internal Examinations
                      _buildInternalMarksTab(student, isMobile),

                      // Tab 4: External & Board Qualifications (SSLC, Plus Two, etc.)
                      _buildExternalQualificationsTab(student, isMobile),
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

  // ==================== PROFILE HEADER CARD ====================
  Widget _buildStudentHeaderCard(StudentModel student, bool isMobile) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StudentAvatar(
                  photoUrl: student.photoUrl,
                  name: student.name,
                  radius: isMobile ? 28 : 36,
                  showInitialsFallback: true,
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              student.name,
                              style: GoogleFonts.outfit(
                                fontSize: isMobile ? 18 : 22,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: student.status.toLowerCase() == 'active'
                                  ? AppTheme.success.withValues(alpha: 0.1)
                                  : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              student.status.toUpperCase(),
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: student.status.toLowerCase() == 'active'
                                    ? AppTheme.success
                                    : AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (student.registerNumber.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEDE9FE),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFDDD6FE)),
                              ),
                              child: Text(
                                'Reg: ${student.registerNumber}',
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF6D28D9),
                                ),
                              ),
                            ),
                          _buildHeaderBadge('Roll No: ${student.rollNumber.isNotEmpty ? student.rollNumber : "-"}'),
                          _buildHeaderBadge('Batch: ${student.batchName.isNotEmpty ? student.batchName : "Standard"}'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: AppTheme.borderLight, height: 1),
            const SizedBox(height: 14),

            // Guardian Contact Details & Personal Info Strip
            Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                _buildInfoChip(
                  Icons.cake_outlined,
                  student.dob != null ? 'DOB: ${student.dobFormatted}' : 'DOB: Not specified',
                ),
                _buildInfoChip(
                  Icons.contact_phone_outlined,
                  student.phone.trim().isNotEmpty
                      ? 'Guardian Phone: ${student.phone.trim()}'
                      : 'Guardian Phone: Not provided',
                ),
                if (student.place.trim().isNotEmpty)
                  _buildInfoChip(Icons.location_on_outlined, 'Place: ${student.place.trim()}'),
                if (student.email.trim().isNotEmpty)
                  _buildInfoChip(Icons.email_outlined, 'Email: ${student.email.trim()}'),
                _buildInfoChip(
                  Icons.calendar_today_outlined,
                  'Enrolled: ${DateFormat("dd MMM yyyy").format(student.createdAt)}',
                ),
              ],
            ),
            const SizedBox(height: 16),
            DownloadProgressReportButton(
              student: student,
              fullWidth: isMobile,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.bgLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppTheme.primary),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  // ==================== REALTIME KPI STRIP ====================
  Widget _buildRealtimeKpiStrip(StudentModel student, List<ClassModel> enrolledClasses, bool isMobile) {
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
                final double kpiRatio = width < 380 ? 1.05 : (width < 440 ? 1.18 : (isMobile ? 1.35 : 1.7));

                return GridView.count(
                  crossAxisCount: crossCount,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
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
                      icon: Icons.menu_book_rounded,
                      iconColor: const Color(0xFF3B82F6),
                      iconBg: const Color(0xFFDBEAFE),
                    ),
                    _buildKPICard(
                      title: 'Evaluations',
                      value: '$examCount',
                      subtitle: 'Published results',
                      icon: Icons.assignment_turned_in_rounded,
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row: title on left, circular icon on right (untouched)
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
          // Centered Metric & Sub-label Section
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Prominent Centered Metric Value
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value, // e.g. "77.8%", "1", "3", "57.0%"
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: Color(0xFF0F172A),
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                // Centered Secondary Description
                Text(
                  subtitle, // e.g. "7 of 9 attended", "Active curriculum"
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.blueGrey.shade400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 0: ATTENDANCE HISTORY ====================
  Widget _buildAttendanceTab(StudentModel student, bool isMobile) {
    return StreamBuilder<List<AttendanceModel>>(
      stream: _firestoreService.getStudentAttendanceStream(student.studentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: SpinKitFadingCircle(color: AppTheme.primary, size: 40));
        }

        final allRecords = snapshot.data ?? [];
        if (allRecords.isEmpty) {
          return Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppTheme.borderLight),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_month_outlined, size: 54, color: Colors.grey.shade400),
                    const SizedBox(height: 12),
                    Text(
                      'No Attendance Records Found',
                      style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Attendance records will appear here once marked by faculty in class sessions.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final dateRange = _getAttendanceDateRange();
        final filteredRecords = allRecords.where((r) => _matchesAttendanceFilter(r, dateRange)).toList();

        // Sort descending by date, then markedAt
        filteredRecords.sort((a, b) {
          final dateCompare = b.date.compareTo(a.date);
          if (dateCompare != 0) return dateCompare;
          return b.markedAt.compareTo(a.markedAt);
        });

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
                // Attendance Summary Banner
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

                // Header with Filter Dropdown
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Text(
                      'Session Log (${filteredRecords.length})',
                      style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    ),
                    _buildAttendanceFilterDropdown(),
                  ],
                ),
                const SizedBox(height: 12),

                // Records List
                Expanded(
                  child: filteredRecords.isEmpty
                      ? Center(
                          child: Text(
                            'No attendance sessions for $_selectedAttendanceFilter',
                            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          itemCount: filteredRecords.length,
                          separatorBuilder: (_, __) => const Divider(height: 1, color: AppTheme.borderLight),
                          itemBuilder: (context, index) {
                            final item = filteredRecords[index];
                            final isPresent = item.isPresent;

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

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              leading: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: isPresent ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isPresent ? Icons.check_rounded : Icons.close_rounded,
                                  color: isPresent ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                item.subjectName.isNotEmpty ? item.subjectName : item.className,
                                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                              ),
                              subtitle: Text(
                                timeStr.isNotEmpty ? '$formattedDate • $timeStr' : formattedDate,
                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                              ),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isPresent ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isPresent ? const Color(0xFFA7F3D0) : const Color(0xFFFECACA),
                                  ),
                                ),
                                child: Text(
                                  isPresent ? 'PRESENT' : 'ABSENT',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isPresent ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                  ),
                                ),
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

  Widget _buildAttendanceFilterDropdown() {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedAttendanceFilter,
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(12),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.primary, size: 18),
          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
          onChanged: (val) => _onAttendanceFilterChanged(val),
          items: const [
            DropdownMenuItem(value: 'All Time', child: Text('All Time')),
            DropdownMenuItem(value: 'Today', child: Text('Today')),
            DropdownMenuItem(value: 'This Week', child: Text('This Week')),
            DropdownMenuItem(value: 'This Month', child: Text('This Month')),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 1: ENROLLED BATCH & SUBJECTS ====================
  Widget _buildSubjectsTab(StudentModel student, List<ClassModel> enrolledClasses, bool isMobile) {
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
            // Batch Information Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.school_rounded, color: AppTheme.primary, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          student.batchName.isNotEmpty ? student.batchName : 'Enrolled Batch',
                          style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Batch ID: ${student.batchId.isNotEmpty ? student.batchId : "Standard"} • ${enrolledClasses.length} Scheduled Courses',
                          style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            Text(
              'Enrolled Subjects & Classes (${enrolledClasses.length})',
              style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
            ),
            const SizedBox(height: 12),

            Expanded(
              child: enrolledClasses.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.menu_book_outlined, size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              'No Active Classes Found',
                              style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Subjects and class schedules assigned to this batch will be listed here.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: enrolledClasses.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final c = enrolledClasses[index];
                        final timingStr = (c.startTime.isNotEmpty && c.endTime.isNotEmpty)
                            ? '${c.startTime} - ${c.endTime}'
                            : (c.startTime.isNotEmpty ? c.startTime : 'Timetable scheduled');

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          child: LayoutBuilder(
                            builder: (context, cardConstraints) {
                              final stackMeta = cardConstraints.maxWidth < 520;
                              final timingBadge = Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  timingStr,
                                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textSecondary),
                                ),
                              );

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryTint,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: const Icon(Icons.menu_book_rounded, color: AppTheme.primary, size: 20),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              c.subject.isNotEmpty ? c.subject : c.className,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Faculty: ${c.teacherName.isNotEmpty ? c.teacherName : "Assigned Teacher"} • Room: ${c.room.isNotEmpty ? c.room : "Regular"}',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (!stackMeta) ...[
                                        const SizedBox(width: 10),
                                        timingBadge,
                                      ],
                                    ],
                                  ),
                                  if (stackMeta) ...[
                                    const SizedBox(height: 8),
                                    Padding(
                                      padding: const EdgeInsets.only(left: 52),
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [timingBadge],
                                      ),
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 2: INTERNAL EXAMINATIONS ====================
  Widget _buildInternalMarksTab(StudentModel student, bool isMobile) {
    return StreamBuilder<List<MarkModel>>(
      stream: _markService.getStudentInternalMarksStream(student.studentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: SpinKitFadingCircle(color: AppTheme.primary, size: 40));
        }

        final marks = snapshot.data ?? [];

        if (marks.isEmpty) {
          return Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppTheme.borderLight),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.assessment_outlined, size: 54, color: Colors.grey.shade400),
                    const SizedBox(height: 12),
                    Text(
                      'No Internal Examination Records Found',
                      style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Internal assessments, term exams, and tests will appear here once entered.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: () => _openMarkEntry(student, examCategory: 'internal'),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Internal Assessment'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return ListView.separated(
          itemCount: marks.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final m = marks[index];
            final percent = m.percentage;

            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppTheme.borderLight),
              ),
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 12 : 16),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.menu_book_rounded, color: AppTheme.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  m.subject,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GradeBadge(grade: m.grade),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${m.examName.isNotEmpty ? m.examName : m.examType} • ${DateFormat("dd MMM yyyy").format(m.examDate)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                          ),
                          if (m.remarks.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Remarks: "${m.remarks}"',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 11, fontStyle: FontStyle.italic, color: AppTheme.textMuted),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${m.marksObtained.toStringAsFixed(1)} / ${m.maxMarks.toStringAsFixed(0)}',
                          style: GoogleFonts.outfit(fontSize: isMobile ? 14 : 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        Text(
                          '${percent.toStringAsFixed(1)}%',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: percent >= 50 ? AppTheme.success : AppTheme.danger,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==================== TAB 3: EXTERNAL & BOARD QUALIFICATIONS ====================
  Widget _buildExternalQualificationsTab(StudentModel student, bool isMobile) {
    return StreamBuilder<List<MarkModel>>(
      stream: _markService.getStudentExternalMarksStream(student.studentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: SpinKitFadingCircle(color: AppTheme.primary, size: 40));
        }

        final qualifications = snapshot.data ?? [];

        if (qualifications.isEmpty) {
          return Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppTheme.borderLight),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.workspace_premium_outlined, size: 54, color: Colors.amber.shade400),
                    const SizedBox(height: 12),
                    Text(
                      'No External Qualifications Recorded',
                      style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'External qualifications like SSLC, Plus Two, Board Results, and Entrance scores can be added here.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: () => _openMarkEntry(student, examCategory: 'external'),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add SSLC / External Qualification'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return ListView.separated(
          itemCount: qualifications.length,
          separatorBuilder: (_, __) => const SizedBox(height: 16),
          itemBuilder: (context, index) {
            final q = qualifications[index];
            return _buildExternalQualificationCard(q, isMobile);
          },
        );
      },
    );
  }

  Widget _buildExternalQualificationCard(MarkModel q, bool isMobile) {
    final hasSubjects = q.subjects.isNotEmpty;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.amber.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade200),
                  ),
                  child: Icon(Icons.workspace_premium_rounded, color: Colors.amber.shade800, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              q.examName.isNotEmpty ? q.examName : 'External Qualification',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          GradeBadge(grade: q.grade),
                          if (q.overallResult.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: q.overallResult == 'Passed'
                                    ? AppTheme.success.withValues(alpha: 0.12)
                                    : AppTheme.danger.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: q.overallResult == 'Passed'
                                      ? AppTheme.success.withValues(alpha: 0.4)
                                      : AppTheme.danger.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                q.overallResult,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: q.overallResult == 'Passed' ? AppTheme.success : AppTheme.danger,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (q.boardName.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Text(
                                q.boardName,
                                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                              ),
                            ),
                          if (q.yearOfPassing.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.purple.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.purple.shade200),
                              ),
                              child: Text(
                                'Passing Year: ${q.yearOfPassing}',
                                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.purple.shade800),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: AppTheme.borderLight, height: 1),
            const SizedBox(height: 14),

            // Overall Score Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 10,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'OVERALL SCORE',
                        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${q.marksObtained.toStringAsFixed(1)} / ${q.maxMarks.toStringAsFixed(0)}',
                        style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PERCENTAGE',
                        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${q.percentage.toStringAsFixed(1)}%',
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: q.percentage >= 50 ? AppTheme.success : AppTheme.danger,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'OVERALL GRADE',
                        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 4),
                      GradeBadge(grade: q.grade),
                    ],
                  ),
                ],
              ),
            ),

            // Subject-wise Breakdown
            if (hasSubjects) ...[
              const SizedBox(height: 16),
              Text(
                'Subject-wise Breakdown (${q.subjects.length} Subjects)',
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: q.subjects.map((sub) {
                  final sName = sub['name']?.toString() ?? sub['subject']?.toString() ?? 'Subject';
                  final sMarks = sub['marksObtained']?.toString() ?? '0';
                  final sMax = sub['maxMarks']?.toString() ?? '100';
                  final sGrade = sub['grade']?.toString() ?? 'F';

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            sName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$sMarks/$sMax',
                          style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary),
                        ),
                        const SizedBox(width: 8),
                        GradeBadge(grade: sGrade),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],

            if (q.remarks.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'Remarks: "${q.remarks}"',
                style: GoogleFonts.inter(fontSize: 11, fontStyle: FontStyle.italic, color: AppTheme.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
