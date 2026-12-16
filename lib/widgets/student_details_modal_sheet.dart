import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/route_guard.dart';
import '../models/student_model.dart';
import '../models/attendance_model.dart';
import '../models/class_model.dart';
import '../models/mark_model.dart';
import '../providers/academic_provider.dart';
import '../services/firestore_service.dart';
import '../services/mark_service.dart';
import '../screens/admin/student_detail_screen.dart';
import 'student_avatar.dart';
import 'grade_badge.dart';
import 'student_activity_report_card.dart';
import 'student_progress_report_sheet.dart';
import 'student_projects_section.dart';
import 'attendance_record_actions.dart';

class StudentDetailsModalSheet extends StatelessWidget {
  final StudentModel student;

  const StudentDetailsModalSheet({
    super.key,
    required this.student,
  });

  static Future<void> show(
    BuildContext context, {
    required StudentModel student,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StudentDetailsModalSheet(student: student),
    );
  }

  void _navigateToFullScreen(BuildContext context) {
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudentDetailScreen(
          student: student,
          studentId: student.studentId,
          batchId: student.batchId,
        ),
        settings: RouteSettings(
          name: AppRoutes.studentDetail,
          arguments: student,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context, listen: false);
    final firestoreService = FirestoreService();
    final markService = MarkService();

    final enrolledClasses = academic.classes
        .where((c) => c.batchId == student.batchId)
        .toList()
      ..sort(ClassModel.compareByStartTime);
    final isMobile = MediaQuery.of(context).size.width < 700;
    final maxHeight = MediaQuery.of(context).size.height * 0.90;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag Handle
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Header Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.school_rounded, size: 14, color: AppTheme.primary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Student Profile',
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _navigateToFullScreen(context),
                  icon: const Icon(Icons.open_in_full_rounded, size: 14, color: AppTheme.primary),
                  label: Text(
                    'Full Profile',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primary,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    backgroundColor: AppTheme.primaryTint,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 20, color: Color(0xFF1D4314)),
                  tooltip: 'Download Full Progress Report (PDF)',
                  onPressed: () => StudentProgressReportSheet.show(
                    context,
                    student: student,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 2),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20, color: AppTheme.textSecondary),
                  onPressed: () => Navigator.pop(context),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const Divider(height: 16, color: AppTheme.borderLight),

          // Scrollable Body Content
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Identity Card
                  _buildIdentityCard(context, isMobile),
                  const SizedBox(height: 16),

                  // Realtime KPIs: Attendance & Academics
                  _buildRealtimeKpiGrid(firestoreService, markService, enrolledClasses, isMobile),
                  const SizedBox(height: 20),

                  // Guardian & Personal Contact Info
                  _buildSectionHeader(Icons.contact_phone_outlined, 'Guardian & Contact Details'),
                  const SizedBox(height: 10),
                  _buildContactCard(),
                  const SizedBox(height: 20),

                  // Enrolled Batch & Subjects
                  _buildSectionHeader(Icons.menu_book_rounded, 'Enrolled Batch & Subjects'),
                  const SizedBox(height: 10),
                  _buildSubjectsList(enrolledClasses),
                  const SizedBox(height: 20),

                  // Recent Attendance Log
                  _buildSectionHeader(Icons.fact_check_outlined, 'Attendance History'),
                  const SizedBox(height: 10),
                  _buildRecentAttendanceList(firestoreService),
                  const SizedBox(height: 20),

                  // Published Marks & Evaluations
                  _buildSectionHeader(Icons.assessment_outlined, 'Published Marks & Evaluations'),
                  const SizedBox(height: 10),
                  _buildPublishedMarksList(markService),
                  const SizedBox(height: 20),

                  // Activity & Sulook Report (Daily + Monthly Summary %)
                  StudentActivityReportCard(
                    studentId: student.studentId,
                    studentName: student.name,
                    compact: true,
                  ),
                  const SizedBox(height: 16),

                  // Projects & Assignments
                  StudentProjectsSection(
                    studentId: student.studentId,
                    studentName: student.name,
                    student: student,
                    compact: true,
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildIdentityCard(BuildContext context, bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StudentAvatar(
            photoUrl: student.photoUrl,
            name: student.name,
            radius: isMobile ? 26 : 32,
            showInitialsFallback: true,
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
                        student.name,
                        style: GoogleFonts.outfit(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: student.status.toLowerCase() == 'active'
                            ? AppTheme.success.withValues(alpha: 0.12)
                            : Colors.grey.shade200,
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
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (student.registerNumber.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDE9FE),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFFDDD6FE)),
                        ),
                        child: Text(
                          student.registerNumber,
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF6D28D9),
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Text(
                        'Roll: ${student.rollNumber.isNotEmpty ? student.rollNumber : "-"}',
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Text(
                        student.batchName.isNotEmpty ? student.batchName : 'Standard Batch',
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRealtimeKpiGrid(
    FirestoreService firestoreService,
    MarkService markService,
    List<ClassModel> enrolledClasses,
    bool isMobile,
  ) {
    return StreamBuilder<List<AttendanceModel>>(
      stream: firestoreService.getStudentAttendanceStream(student.studentId),
      builder: (context, attSnap) {
        return StreamBuilder<List<MarkModel>>(
          stream: markService.getStudentMarksStream(student.studentId),
          builder: (context, markSnap) {
            final attRecords = attSnap.data ?? [];
            final totalSessions = attRecords.length;
            final presentCount = attRecords.where((a) => a.isPresent).length;
            final attPercentage = totalSessions > 0
                ? ((presentCount / totalSessions) * 100).toStringAsFixed(1)
                : '100.0';

            final marksList = markSnap.data ?? [];
            final examCount = marksList.length;
            final internalAvg = MarkModel.calculateInternalAveragePercent(marksList);
            final avgScoreDisplay =
                internalAvg != null ? '${internalAvg.toStringAsFixed(1)}%' : 'N/A';

            return LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 540;
                if (isNarrow) {
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildMiniKpi(
                              title: 'Attendance',
                              value: '$attPercentage%',
                              subtitle: '$presentCount/$totalSessions sessions',
                              color: const Color(0xFF10B981),
                              bg: const Color(0xFFD1FAE5),
                              icon: Icons.fact_check_rounded,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildMiniKpi(
                              title: 'Subjects',
                              value: '${enrolledClasses.length}',
                              subtitle: 'Batch classes',
                              color: const Color(0xFF3B82F6),
                              bg: const Color(0xFFDBEAFE),
                              icon: Icons.menu_book_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _buildMiniKpi(
                              title: 'Evaluations',
                              value: '$examCount',
                              subtitle: 'Published results',
                              color: const Color(0xFFF59E0B),
                              bg: const Color(0xFFFEF3C7),
                              icon: Icons.assignment_turned_in_rounded,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildMiniKpi(
                              title: 'Average Score',
                              value: avgScoreDisplay,
                              subtitle: 'Internal exam average',
                              color: AppTheme.primary,
                              bg: AppTheme.primaryTint,
                              icon: Icons.military_tech_rounded,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(
                      child: _buildMiniKpi(
                        title: 'Attendance',
                        value: '$attPercentage%',
                        subtitle: '$presentCount/$totalSessions sessions',
                        color: const Color(0xFF10B981),
                        bg: const Color(0xFFD1FAE5),
                        icon: Icons.fact_check_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMiniKpi(
                        title: 'Enrolled Subjects',
                        value: '${enrolledClasses.length}',
                        subtitle: 'Batch classes',
                        color: const Color(0xFF3B82F6),
                        bg: const Color(0xFFDBEAFE),
                        icon: Icons.menu_book_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMiniKpi(
                        title: 'Evaluations',
                        value: '$examCount',
                        subtitle: 'Published marks',
                        color: const Color(0xFFF59E0B),
                        bg: const Color(0xFFFEF3C7),
                        icon: Icons.assignment_turned_in_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMiniKpi(
                        title: 'Average Score',
                        value: avgScoreDisplay,
                        subtitle: 'Internal exam average',
                        color: AppTheme.primary,
                        bg: AppTheme.primaryTint,
                        icon: Icons.military_tech_rounded,
                      ),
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

  Widget _buildMiniKpi({
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required Color bg,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, size: 12, color: color),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
            ),
          ),
          Text(
            subtitle,
            style: GoogleFonts.inter(fontSize: 10, color: AppTheme.textMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          _buildInfoRow(
            Icons.cake_outlined,
            'Date of Birth (DOB)',
            student.dob != null ? student.dobFormatted : 'Not Specified',
            isMuted: student.dob == null,
          ),
          const Divider(height: 16, color: AppTheme.borderLight),
          _buildInfoRow(
            Icons.contact_phone_outlined,
            'Guardian / Primary Contact',
            student.phone.trim().isNotEmpty ? student.phone.trim() : 'No phone provided',
            isMuted: student.phone.trim().isEmpty,
          ),
          if (student.place.trim().isNotEmpty) ...[
            const Divider(height: 16, color: AppTheme.borderLight),
            _buildInfoRow(
              Icons.location_on_outlined,
              'Address / Place',
              student.place.trim(),
            ),
          ],
          if (student.email.trim().isNotEmpty) ...[
            const Divider(height: 16, color: AppTheme.borderLight),
            _buildInfoRow(
              Icons.email_outlined,
              'Email Address',
              student.email.trim(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, {bool isMuted = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 16, color: AppTheme.primary),
        ),
        const SizedBox(width: 10),
        Flexible(
          flex: 2,
          child: Text(
            label,
            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isMuted ? AppTheme.textMuted : AppTheme.textPrimary,
              fontStyle: isMuted ? FontStyle.italic : FontStyle.normal,
            ),
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildSubjectsList(List<ClassModel> classes) {
    if (classes.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Center(
          child: Text(
            'No subjects currently registered for this batch.',
            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textMuted),
          ),
        ),
      );
    }

    return Column(
      children: classes.map((c) {
        final hasTiming = c.startTime.isNotEmpty && c.endTime.isNotEmpty;
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stackTiming = constraints.maxWidth < 460;
              final timingWidget = hasTiming
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryTint,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.schedule_rounded, size: 12, color: AppTheme.primary),
                          const SizedBox(width: 4),
                          Text(
                            '${c.startTime} - ${c.endTime}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : null;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryTint,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.menu_book_rounded, color: AppTheme.primary, size: 18),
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
                              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Teacher: ${c.teacherName.isNotEmpty ? c.teacherName : "Faculty"} • Room: ${c.room.isNotEmpty ? c.room : "Regular"}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (!stackTiming && timingWidget != null) ...[
                        const SizedBox(width: 8),
                        timingWidget,
                      ],
                    ],
                  ),
                  if (stackTiming && timingWidget != null) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(left: 46),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [timingWidget],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRecentAttendanceList(FirestoreService firestoreService) {
    return StreamBuilder<List<AttendanceModel>>(
      stream: firestoreService.getStudentAttendanceStream(student.studentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: Padding(padding: EdgeInsets.all(12), child: SpinKitFadingCircle(color: AppTheme.primary, size: 24)));
        }

        final records = snapshot.data ?? [];
        if (records.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Center(
              child: Text(
                'No attendance records found for this student.',
                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textMuted),
              ),
            ),
          );
        }

        // Show top 5 recent entries
        final sorted = List<AttendanceModel>.from(records)
          ..sort((a, b) => b.markedAt.compareTo(a.markedAt));
        final recent = sorted.take(5).toList();

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            children: recent.map((item) {
              final style = AttendanceRecordActions.styleForStatus(item.status);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppTheme.borderLight, width: 0.8)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: style.bg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.isPresent
                            ? Icons.check_rounded
                            : (item.isLate
                                ? Icons.schedule_rounded
                                : (item.isMedical
                                    ? Icons.medical_services_outlined
                                    : Icons.close_rounded)),
                        size: 14,
                        color: style.fg,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.subjectName.isNotEmpty ? item.subjectName : item.className,
                            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                          ),
                          Text(
                            item.date.isNotEmpty ? item.date : DateFormat('dd MMM yyyy').format(item.markedAt),
                            style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    AttendanceRecordActions.buildStatusBadge(item.status, compact: true),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildPublishedMarksList(MarkService markService) {
    return StreamBuilder<List<MarkModel>>(
      stream: markService.getStudentMarksStream(student.studentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: Padding(padding: EdgeInsets.all(12), child: SpinKitFadingCircle(color: AppTheme.primary, size: 24)));
        }

        final marks = snapshot.data ?? [];
        if (marks.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Center(
              child: Text(
                'No marks or evaluation records published yet.',
                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textMuted),
              ),
            ),
          );
        }

        final topMarks = marks.take(4).toList();

        return Column(
          children: topMarks.map((m) {
            final percent = m.isInternalExam ? m.effectivePercentage : m.overallPercentage;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.subject,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        Text(
                          '${m.examName.isNotEmpty ? m.examName : m.examType} • ${DateFormat("dd MMM yyyy").format(m.examDate)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GradeBadge(grade: m.grade),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${m.marksObtained.toStringAsFixed(1)} / ${m.maxMarks.toStringAsFixed(0)}',
                        style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                      Text(
                        '${percent.toStringAsFixed(1)}%',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: percent >= 50 ? AppTheme.success : AppTheme.danger,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
