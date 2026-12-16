import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import '../core/app_theme.dart';
import '../models/student_model.dart';
import '../models/student_project_model.dart';
import '../services/pdf_common_utils.dart';
import '../services/project_report_pdf_service.dart';
import '../services/project_service.dart';

/// Displays assigned Projects & Tasks for a single student with deadline
/// highlights, status badges, optional student submission action, graded
/// scores/remarks, and dedicated Projects PDF export.
class StudentProjectsSection extends StatefulWidget {
  final String studentId;
  final String studentName;
  final StudentModel? student;
  final bool allowStudentSubmission;
  final bool compact;

  const StudentProjectsSection({
    super.key,
    required this.studentId,
    required this.studentName,
    this.student,
    this.allowStudentSubmission = false,
    this.compact = false,
  });

  @override
  State<StudentProjectsSection> createState() => _StudentProjectsSectionState();
}

enum _StudentProjectFilter { all, pending, submitted, evaluated }

class _StudentProjectsSectionState extends State<StudentProjectsSection> {
  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  final ProjectService _projectService = ProjectService();
  late Stream<List<StudentProjectModel>> _projectsStream;
  _StudentProjectFilter _filter = _StudentProjectFilter.all;
  bool _isExportingPdf = false;

  @override
  void initState() {
    super.initState();
    _projectsStream = _projectService.streamProjects(studentId: widget.studentId);
  }

  @override
  void didUpdateWidget(covariant StudentProjectsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentId != widget.studentId) {
      _projectsStream =
          _projectService.streamProjects(studentId: widget.studentId);
    }
  }

  String _fmtDateKey(String key) {
    final parsed = StudentProjectModel.parseDateKey(key);
    if (parsed == null) return key.trim().isNotEmpty ? key.trim() : '-';
    return DateFormat('dd MMM yyyy').format(parsed);
  }

  String _fmtScore(double value) {
    return (value - value.truncateToDouble()).abs() < 0.01
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }

  Future<void> _openSubmitDialog(StudentProjectModel project) async {
    final noteCtrl = TextEditingController(text: project.submissionNote);
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _emeraldMint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.task_alt_rounded,
                  color: _forestGreen,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Mark Project Submitted',
                  style: GoogleFonts.outfit(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  project.projectName,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _forestGreen,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Due: ${_fmtDateKey(project.dueDate)} • Max Marks: ${_fmtScore(project.maxMarks)}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: noteCtrl,
                  maxLines: 3,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Submission Note / Link (Optional)',
                    hintText:
                        'Add a brief note, Google Drive link, or completion summary...',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      setDialogState(() => isSaving = true);
                      try {
                        await _projectService.markAsSubmitted(
                          project: project,
                          submissionNote: noteCtrl.text,
                        );
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Marked "${project.projectName}" as Submitted.',
                              ),
                              backgroundColor: _forestGreen,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Could not update status: $e'),
                              backgroundColor: AppTheme.danger,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    },
              icon: isSaving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 17),
              label: const Text('Submit Project'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _forestGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );

    noteCtrl.dispose();
  }

  Future<void> _exportStudentProjectsPdf(
    List<StudentProjectModel> projects,
  ) async {
    if (_isExportingPdf) return;
    final studentObj = widget.student;
    if (studentObj == null) return;
    setState(() => _isExportingPdf = true);
    try {
      final bytes = await ProjectReportPdfService.generateStudentProjectsPdf(
        student: studentObj,
        projects: projects,
      );
      final fileName =
          ProjectReportPdfService.buildStudentProjectsFileName(studentObj);
      await PdfCommonUtils.dispatchPdf(
        bytes: bytes,
        fileName: fileName,
        format: PdfPageFormat.a4,
        downloadOrShare: kIsWeb,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Projects report ready: $fileName'),
            backgroundColor: _forestGreen,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not export Projects PDF: $e'),
            backgroundColor: AppTheme.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<StudentProjectModel>>(
      stream: _projectsStream,
      builder: (context, snapshot) {
        final projects = snapshot.data ?? const [];
        final pendingCount = projects.where((p) => p.isPending).length;
        final submittedCount = projects.where((p) => p.isSubmitted).length;
        final evaluatedCount = projects.where((p) => p.isEvaluated).length;
        final avgPct = StudentProjectModel.calculateAveragePercent(projects);

        final visible = projects.where((p) {
          switch (_filter) {
            case _StudentProjectFilter.pending:
              return p.isPending;
            case _StudentProjectFilter.submitted:
              return p.isSubmitted;
            case _StudentProjectFilter.evaluated:
              return p.isEvaluated;
            case _StudentProjectFilter.all:
              return true;
          }
        }).toList();

        return Container(
          padding: EdgeInsets.all(widget.compact ? 14 : 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.borderLight),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: _emeraldMint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.work_outline_rounded,
                      color: _forestGreen,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Projects & Tasks',
                          style: GoogleFonts.outfit(
                            fontSize: widget.compact ? 16 : 17.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          projects.isEmpty
                              ? 'Assigned projects & submission tracking'
                              : '${projects.length} Assigned • $evaluatedCount Graded',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (avgPct != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _emeraldMint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Avg ${avgPct.toStringAsFixed(1)}%',
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: _forestGreen,
                        ),
                      ),
                    ),
                  if (widget.student != null && projects.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: _isExportingPdf
                          ? null
                          : () => _exportStudentProjectsPdf(projects),
                      icon: _isExportingPdf
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _forestGreen,
                              ),
                            )
                          : const Icon(
                              Icons.picture_as_pdf_rounded,
                              size: 20,
                              color: _forestGreen,
                            ),
                      tooltip: 'Download Projects PDF',
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ],
              ),
              if (projects.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _buildMiniFilterChip(
                      'All (${projects.length})',
                      _StudentProjectFilter.all,
                    ),
                    _buildMiniFilterChip(
                      'Pending ($pendingCount)',
                      _StudentProjectFilter.pending,
                    ),
                    _buildMiniFilterChip(
                      'Submitted ($submittedCount)',
                      _StudentProjectFilter.submitted,
                    ),
                    _buildMiniFilterChip(
                      'Evaluated ($evaluatedCount)',
                      _StudentProjectFilter.evaluated,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              if (snapshot.connectionState == ConnectionState.waiting &&
                  projects.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: CircularProgressIndicator(color: _forestGreen),
                  ),
                )
              else if (projects.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.assignment_turned_in_outlined,
                        size: 32,
                        color: AppTheme.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No Projects Assigned Yet',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Assignments and tasks given to ${widget.studentName} will appear here.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'No projects in this status category.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                )
              else
                ...visible.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildProjectCard(p),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMiniFilterChip(String label, _StudentProjectFilter target) {
    final active = _filter == target;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: _emeraldMint,
      labelStyle: GoogleFonts.inter(
        fontSize: 11.5,
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        color: active ? _forestGreen : AppTheme.textSecondary,
      ),
      side: BorderSide(color: active ? _forestGreen : AppTheme.borderLight),
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _filter = target),
    );
  }

  Widget _buildProjectCard(StudentProjectModel p) {
    late final Color statusBg;
    late final Color statusFg;
    late final String statusLabel;

    if (p.isEvaluated) {
      statusBg = const Color(0xFFD1FAE5);
      statusFg = const Color(0xFF065F46);
      statusLabel = 'Evaluated';
    } else if (p.isSubmitted) {
      statusBg = const Color(0xFFE0F2FE);
      statusFg = const Color(0xFF0369A1);
      statusLabel = 'Submitted';
    } else {
      statusBg = const Color(0xFFFEF3C7);
      statusFg = const Color(0xFF92400E);
      statusLabel = 'Pending';
    }

    final pct = p.percentage;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFCF9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: p.isOverdue
              ? const Color(0xFFFCA5A5)
              : AppTheme.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  p.projectName,
                  style: GoogleFonts.outfit(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (p.isOverdue)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            size: 12,
                            color: Color(0xFFB91C1C),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'Overdue',
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFB91C1C),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (p.isDueSoon)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Due Soon',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF92400E),
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusLabel,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusFg,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (p.taskDescription.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              p.taskDescription,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                height: 1.4,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _buildMetaPill(
                Icons.calendar_today_rounded,
                'Assigned: ${_fmtDateKey(p.assignedDate)}',
              ),
              _buildMetaPill(
                Icons.event_available_rounded,
                'Due: ${_fmtDateKey(p.dueDate)}',
                color: p.isOverdue
                    ? const Color(0xFFB91C1C)
                    : (p.isDueSoon ? const Color(0xFFD97706) : null),
              ),
              if (p.submittedDate.isNotEmpty)
                _buildMetaPill(
                  Icons.check_circle_outline_rounded,
                  'Submitted: ${_fmtDateKey(p.submittedDate)}',
                  color: const Color(0xFF0369A1),
                ),
              _buildMetaPill(
                Icons.workspace_premium_outlined,
                'Max: ${_fmtScore(p.maxMarks)}',
              ),
            ],
          ),
          if (p.submissionNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Submission Note: ${p.submissionNote}',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF0369A1),
              ),
            ),
          ],
          if (p.isEvaluated && p.marksObtained != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: _emeraldMint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _forestGreen.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Marks Obtained: ${_fmtScore(p.marksObtained!)} / ${_fmtScore(p.maxMarks)}',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: _forestGreen,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${pct!.toStringAsFixed(1)}% • ${p.grade}',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: _forestGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (p.remarks.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Remarks: ${p.remarks}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (widget.allowStudentSubmission && p.isPending) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                onPressed: () => _openSubmitDialog(p),
                icon: const Icon(Icons.task_alt_rounded, size: 16),
                label: Text(
                  'Mark as Submitted',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _forestGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetaPill(IconData icon, String label, {Color? color}) {
    final c = color ?? AppTheme.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: c),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: color != null ? FontWeight.w700 : FontWeight.w500,
            color: c,
          ),
        ),
      ],
    );
  }
}
