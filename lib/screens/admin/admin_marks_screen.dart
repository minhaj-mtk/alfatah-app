import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'admin_shell_screen.dart';
import '../teacher/teacher_marks_screen.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';
import '../../core/constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/academic_provider.dart';
import '../../providers/mark_provider.dart';
import '../../models/mark_model.dart';
import '../../models/student_model.dart';
import '../../services/marks_pdf_service.dart';
import '../../widgets/grade_badge.dart';
import '../../widgets/marks_pdf_export_sheet.dart';
import '../../widgets/student_avatar.dart';

class AdminMarksScreen extends StatefulWidget {
  const AdminMarksScreen({Key? key}) : super(key: key);

  @override
  State<AdminMarksScreen> createState() => _AdminMarksScreenState();
}

class _AdminMarksScreenState extends State<AdminMarksScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openEnterMarks() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const TeacherMarksScreen(
          isAdminMode: true,
          backButtonLabel: 'Back to Marks Audit',
        ),
      ),
    );
  }

  void _openAuditMarksPdf(
    MarkProvider markProv,
    AcademicProvider academic,
  ) {
    final list = markProv.filteredMarks;
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No marks match your current filter to export.'),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    String batchLabel = 'All Batches';
    if (markProv.adminFilterClassId != null) {
      final clsMatches = academic.classes
          .where((c) => c.classId == markProv.adminFilterClassId)
          .toList();
      if (clsMatches.isNotEmpty) {
        final cls = clsMatches.first;
        batchLabel = cls.batchName.isNotEmpty ? cls.batchName : cls.className;
      }
    } else {
      final batches = list
          .map((m) => m.batch.isNotEmpty ? m.batch : m.section)
          .where((b) => b.trim().isNotEmpty)
          .toSet();
      if (batches.length == 1) {
        batchLabel = batches.first;
      }
    }

    final uniqueSubjects = list
        .map((m) => m.subject.trim())
        .where((s) => s.isNotEmpty)
        .toSet();
    final subjectLabel = markProv.adminFilterSubject ??
        (uniqueSubjects.length == 1 ? uniqueSubjects.first : 'All Subjects');

    final uniqueExams = list
        .map((m) => m.examName.isNotEmpty ? m.examName : m.examType)
        .where((e) => e.trim().isNotEmpty)
        .toSet();
    final examLabel = markProv.adminFilterExamType ??
        (uniqueExams.length == 1 ? uniqueExams.first : 'All Examinations');

    final allInternal = list.every((m) => m.isInternalExam);
    final allExternal = list.every((m) => !m.isInternalExam);
    final categoryLabel = allInternal
        ? 'Internal / Institutional'
        : (allExternal ? 'External / Board' : 'Internal & External');

    final uniqueStudentIds = list.map((m) => m.studentId).toSet();
    StudentModel? singleStudent;
    if (uniqueStudentIds.length == 1) {
      final sid = uniqueStudentIds.first;
      for (final s in academic.students) {
        if (s.studentId == sid) {
          singleStudent = s;
          break;
        }
      }
    }

    final uniqueMax = list.map((m) => m.maxMarks).toSet();
    final maxMarksLabel = uniqueMax.length == 1
        ? uniqueMax.first.toStringAsFixed(0)
        : 'Varies';

    MarksPdfExportSheet.showBatchSheet(
      context,
      examCategoryLabel: categoryLabel,
      examName: examLabel,
      subjectName: subjectLabel,
      batchName: batchLabel,
      examDate: list.first.examDate,
      maxMarksLabel: maxMarksLabel,
      rows: MarksPdfService.fromAuditMarks(list),
      includeSubjectColumn: uniqueSubjects.length > 1,
      matchedSingleStudent: singleStudent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final markProv = Provider.of<MarkProvider>(context);
    final academic = Provider.of<AcademicProvider>(context);
    final auth = Provider.of<AuthProvider>(context);

    final filteredList = markProv.filteredMarks;
    final stats = markProv.adminStats;

    return AdminShellScreen(
      title: 'Marks & Academic Audit',
      activeRoute: AppRoutes.adminMarks,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = ResponsiveUtils.isMobile(constraints.maxWidth);
          final padding = ResponsiveUtils.pagePadding(constraints.maxWidth);

          return SingleChildScrollView(
            padding: EdgeInsets.all(padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header & Title
                if (isMobile) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Student Marks Management',
                        style: GoogleFonts.outfit(fontSize: 21, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'View, audit, edit, and filter student assessment records across all classes and subjects.',
                        style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _openAuditMarksPdf(markProv, academic),
                            icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                            label: const Text('Download / Print Marks PDF'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF1D4314),
                              backgroundColor: Colors.white,
                              side: BorderSide(
                                color: const Color(0xFF1D4314).withValues(alpha: 0.45),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _openEnterMarks,
                            icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
                            label: const Text('Enter Marks'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Student Marks Management',
                              style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                            ),
                            Text(
                              'View, audit, edit, and filter student assessment records across all classes and subjects.',
                              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _openAuditMarksPdf(markProv, academic),
                            icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                            label: const Text('Download / Print Marks PDF'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF1D4314),
                              backgroundColor: Colors.white,
                              side: BorderSide(
                                color: const Color(0xFF1D4314).withValues(alpha: 0.45),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _openEnterMarks,
                            icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
                            label: const Text('Enter Marks'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                const SizedBox(height: 20),

                // Stat Cards Overview
                _buildAnalyticsRow(stats, isMobile),
                const SizedBox(height: 20),

                // Filters & Search Card
                _buildFilterAndSearchCard(markProv, academic, isMobile),
                const SizedBox(height: 20),

                // Content View: Table or Mobile Card List
                if (filteredList.isEmpty)
                  _buildEmptyState(markProv)
                else if (isMobile)
                  _buildMobileList(filteredList, markProv, auth.currentUser?.uid ?? 'admin', academic)
                else
                  _buildDesktopTable(filteredList, markProv, auth.currentUser?.uid ?? 'admin', academic),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==================== STATS ROW ====================
  Widget _buildAnalyticsRow(Map<String, dynamic> stats, bool isMobile) {
    final int total = stats['total'] ?? 0;
    final double avg = stats['averagePercent'] ?? 0.0;
    final bool hasInternalAverage = stats['hasInternalAverage'] == true;
    final double highest = stats['highest'] ?? 0.0;
    final Map<String, int> grades = stats['grades'] ?? {};

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final int crossAxisCount = width < 380 ? 1 : (width < 650 ? 2 : 4);
        final double aspectRatio = width < 380 ? 2.6 : (isMobile ? 1.35 : 2.1);

        return GridView.count(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: aspectRatio,
          children: [
            _buildStatItem('Total Records', total.toString(), Icons.assignment_rounded, AppTheme.primary),
            _buildStatItem(
              'Internal Average',
              hasInternalAverage ? '${avg.toStringAsFixed(1)}%' : 'N/A',
              Icons.trending_up_rounded,
              AppTheme.secondary,
            ),
            _buildStatItem('Highest Mark', highest.toStringAsFixed(0), Icons.workspace_premium_rounded, AppTheme.warning),
            _buildGradeBreakdownItem(grades),
          ],
        );
      },
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textMuted),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGradeBreakdownItem(Map<String, int> grades) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Grade Spread',
              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: grades.entries.map((e) {
                return Text(
                  '${e.key}: ${e.value}',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textSecondary),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== FILTERS & SEARCH CARD ====================
  Widget _buildFilterAndSearchCard(
    MarkProvider markProv,
    AcademicProvider academic,
    bool isMobile,
  ) {
    // Unique subjects from classes
    final subjectSet = <String>{'All'};
    for (var c in academic.classes) {
      if (c.subject.isNotEmpty) subjectSet.add(c.subject);
    }
    for (var m in markProv.allMarks) {
      if (m.subject.isNotEmpty) subjectSet.add(m.subject);
    }

    return Card(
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
            // Search Input
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by student name, roll number, or subject...',
                prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.textSecondary),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          markProv.setAdminSearchQuery('');
                        },
                      )
                    : null,
              ),
              onChanged: (val) => markProv.setAdminSearchQuery(val),
            ),
            const SizedBox(height: 16),

            // Dropdown filters
            if (isMobile) ...[
              _buildClassFilterDropdown(markProv, academic),
              const SizedBox(height: 10),
              _buildSubjectFilterDropdown(markProv, subjectSet.toList()),
              const SizedBox(height: 10),
              _buildExamFilterDropdown(markProv),
            ] else ...[
              Row(
                children: [
                  Expanded(child: _buildClassFilterDropdown(markProv, academic)),
                  const SizedBox(width: 14),
                  Expanded(child: _buildSubjectFilterDropdown(markProv, subjectSet.toList())),
                  const SizedBox(width: 14),
                  Expanded(child: _buildExamFilterDropdown(markProv)),
                  const SizedBox(width: 14),
                  OutlinedButton.icon(
                    onPressed: () {
                      _searchController.clear();
                      markProv.clearAdminFilters();
                    },
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                    label: const Text('Reset'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      foregroundColor: AppTheme.textSecondary,
                      side: const BorderSide(color: AppTheme.borderLight),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildClassFilterDropdown(MarkProvider markProv, AcademicProvider academic) {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Class',
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      value: markProv.adminFilterClassId ?? 'All',
      items: [
        const DropdownMenuItem(value: 'All', child: Text('All Classes', maxLines: 1, overflow: TextOverflow.ellipsis)),
        ...academic.classes.map((c) {
          return DropdownMenuItem(
            value: c.classId,
            child: Text('${c.className} (${c.batchName})', maxLines: 1, overflow: TextOverflow.ellipsis),
          );
        }),
      ],
      onChanged: (val) => markProv.setAdminFilterClassId(val),
    );
  }

  Widget _buildSubjectFilterDropdown(MarkProvider markProv, List<String> subjects) {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Subject',
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      value: markProv.adminFilterSubject ?? 'All',
      items: subjects.map((sub) {
        return DropdownMenuItem(value: sub, child: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis));
      }).toList(),
      onChanged: (val) => markProv.setAdminFilterSubject(val),
    );
  }

  Widget _buildExamFilterDropdown(MarkProvider markProv) {
    final exams = ['All', ...AppConstants.examTypes];
    return DropdownButtonFormField<String>(
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Exam Type',
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      value: markProv.adminFilterExamType ?? 'All',
      items: exams.map((ex) {
        return DropdownMenuItem(value: ex, child: Text(ex, maxLines: 1, overflow: TextOverflow.ellipsis));
      }).toList(),
      onChanged: (val) => markProv.setAdminFilterExamType(val),
    );
  }

  // ==================== EMPTY STATE ====================
  Widget _buildEmptyState(MarkProvider markProv) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(48),
        child: Column(
          children: [
            Icon(Icons.inventory_2_outlined, size: 48, color: AppTheme.textMuted.withValues(alpha: 0.6)),
            const SizedBox(height: 12),
            Text(
              'No marks records match your criteria.',
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              'Try changing filters or clearing search terms.',
              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== DESKTOP TABLE ====================
  Widget _buildDesktopTable(
    List<MarkModel> marks,
    MarkProvider markProv,
    String adminId,
    AcademicProvider academic,
  ) {
    final dateFormat = DateFormat('dd MMM yyyy, hh:mm a');

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 950),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
              dataRowMinHeight: 60,
              dataRowMaxHeight: 66,
              horizontalMargin: 20,
              columnSpacing: 24,
              columns: [
                DataColumn(
                  label: Text('ROLL NO', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('STUDENT', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('EXAM', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('SUBJECT', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('MARKS', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('PERCENT', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('GRADE', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('UPDATED AT', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('ACTIONS', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
              ],
              rows: marks.map((m) {
                final matchedStudent = academic.students.where((s) => s.studentId == m.studentId || (s.batchId == m.batch && s.rollNumber == m.rollNo)).firstOrNull;
                return DataRow(
                  cells: [
                    // Roll No
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          m.rollNo.isNotEmpty ? m.rollNo : '-',
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                      ),
                    ),

                    // Student Name with Avatar
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StudentAvatar(
                            photoUrl: matchedStudent?.photoUrl,
                            name: m.studentName,
                            radius: 14,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            m.studentName,
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                          ),
                        ],
                      ),
                    ),

                    // Exam
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          m.examType,
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.primary),
                        ),
                      ),
                    ),

                    // Subject
                    DataCell(
                      Text(
                        m.subject,
                        style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                      ),
                    ),

                    // Marks
                    DataCell(
                      Text(
                        '${m.marksObtained.toStringAsFixed(m.marksObtained.truncateToDouble() == m.marksObtained ? 0 : 1)} / ${m.maxMarks.toStringAsFixed(0)}',
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                    ),

                    // Percent
                    DataCell(
                      Text(
                        '${m.percentage.toStringAsFixed(1)}%',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: m.percentage >= 50 ? AppTheme.textPrimary : AppTheme.danger,
                        ),
                      ),
                    ),

                    // Grade Badge
                    DataCell(
                      GradeBadge(grade: m.grade),
                    ),

                    // Updated At
                    DataCell(
                      Text(
                        dateFormat.format(m.updatedAt),
                        style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textMuted),
                      ),
                    ),

                    // Actions (Edit & Delete)
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18, color: AppTheme.primary),
                            tooltip: 'Edit Mark',
                            onPressed: () => _showEditDialog(context, m, markProv, adminId),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppTheme.danger),
                            tooltip: 'Delete Mark',
                            onPressed: () => _confirmDeleteDialog(context, m, markProv),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  // ==================== MOBILE CARD LIST ====================
  Widget _buildMobileList(
    List<MarkModel> marks,
    MarkProvider markProv,
    String adminId,
    AcademicProvider academic,
  ) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: marks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final m = marks[index];
        final matchedStudent = academic.students.where((s) => s.studentId == m.studentId || (s.batchId == m.batch && s.rollNumber == m.rollNo)).firstOrNull;

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StudentAvatar(
                      photoUrl: matchedStudent?.photoUrl,
                      name: m.studentName,
                      radius: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.studentName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                          ),
                          Text(
                            '#${m.rollNo.isNotEmpty ? m.rollNo : "-"}',
                            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GradeBadge(grade: m.grade),
                  ],
                ),
                const SizedBox(height: 10),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '${m.subject} • ${m.examType}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${m.marksObtained.toStringAsFixed(0)} / ${m.maxMarks.toStringAsFixed(0)} (${m.percentage.toStringAsFixed(1)}%)',
                      style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(color: AppTheme.borderLight, height: 1),
                const SizedBox(height: 8),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Section: ${m.section.isNotEmpty ? m.section : "-"}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textMuted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton.icon(
                          onPressed: () => _showEditDialog(context, m, markProv, adminId),
                          icon: const Icon(Icons.edit_outlined, size: 16, color: AppTheme.primary),
                          label: const Text('Edit', style: TextStyle(color: AppTheme.primary)),
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
                        ),
                        TextButton.icon(
                          onPressed: () => _confirmDeleteDialog(context, m, markProv),
                          icon: const Icon(Icons.delete_outline_rounded, size: 16, color: AppTheme.danger),
                          label: const Text('Delete', style: TextStyle(color: AppTheme.danger)),
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==================== EDIT DIALOG ====================
  void _showEditDialog(
    BuildContext context,
    MarkModel mark,
    MarkProvider markProv,
    String adminId,
  ) {
    final marksController = TextEditingController(
      text: mark.marksObtained.toStringAsFixed(mark.marksObtained.truncateToDouble() == mark.marksObtained ? 0 : 1),
    );
    final maxController = TextEditingController(text: mark.maxMarks.toStringAsFixed(0));
    String currentGrade = mark.grade;
    double currentPercent = mark.percentage;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void updateCalc() {
              final obt = double.tryParse(marksController.text.trim()) ?? 0.0;
              final mx = double.tryParse(maxController.text.trim()) ?? 100.0;
              setDialogState(() {
                currentGrade = MarkModel.calculateGrade(obt, mx);
                currentPercent = mx > 0 ? (obt / mx) * 100.0 : 0.0;
              });
            }

            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(
                'Edit Marks: ${mark.studentName}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              content: SizedBox(
                width: ResponsiveUtils.dialogWidth(context, maxWidth: 420),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Exam: ${mark.examType} | Subject: ${mark.subject}',
                        style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: marksController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Marks Obtained'),
                              onChanged: (_) => updateCalc(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: maxController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Max Marks'),
                              onChanged: (_) => updateCalc(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'Calculated: ${currentPercent.toStringAsFixed(1)}%',
                              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ),
                          GradeBadge(grade: currentGrade),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final obt = double.tryParse(marksController.text.trim()) ?? mark.marksObtained;
                    final mx = double.tryParse(maxController.text.trim()) ?? mark.maxMarks;

                    if (obt > mx) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Marks obtained cannot exceed max marks!')),
                      );
                      return;
                    }

                    final updated = mark.copyWith(
                      marksObtained: obt,
                      maxMarks: mx,
                      grade: MarkModel.calculateGrade(obt, mx),
                      updatedBy: adminId,
                      updatedAt: DateTime.now(),
                    );

                    await markProv.saveOrUpdateMark(updated);
                    if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  },
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==================== DELETE DIALOG ====================
  void _confirmDeleteDialog(
    BuildContext context,
    MarkModel mark,
    MarkProvider markProv,
  ) {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Delete Mark Record?',
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: Text(
            'Are you sure you want to delete the mark record for ${mark.studentName} (${mark.subject} - ${mark.examType})?',
            style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await markProv.deleteMark(mark.markId);
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }
}
