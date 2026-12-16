import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../models/batch_model.dart';
import '../../models/student_model.dart';
import '../../models/student_project_model.dart';
import '../../providers/academic_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/pdf_common_utils.dart';
import '../../services/project_report_pdf_service.dart';
import '../../services/project_service.dart';
import '../admin/admin_shell_screen.dart';
import '../teacher/teacher_shell_screen.dart';

/// Shared Admin & Teacher screen for assigning, tracking, grading, and
/// exporting Student Projects & Assignments while keeping each user's role shell.
class ProjectsScreen extends StatefulWidget {
  final bool isAdminMode;

  const ProjectsScreen({
    super.key,
    this.isAdminMode = false,
  });

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

enum _ProjectStatusFilter { all, pending, overdue, submitted, evaluated }

class _ProjectGroupSummary {
  final String groupId;
  final String projectName;
  final String taskDescription;
  final String assignedDate;
  final String dueDate;
  final double maxMarks;
  final String batchId;
  final String batchName;
  final String targetType;
  final List<StudentProjectModel> records;

  const _ProjectGroupSummary({
    required this.groupId,
    required this.projectName,
    required this.taskDescription,
    required this.assignedDate,
    required this.dueDate,
    required this.maxMarks,
    required this.batchId,
    required this.batchName,
    required this.targetType,
    required this.records,
  });

  int get totalCount => records.length;
  int get submittedOrGradedCount =>
      records.where((r) => r.isSubmittedOrEvaluated).length;
  int get evaluatedCount => records.where((r) => r.isEvaluated).length;
  int get overdueCount => records.where((r) => r.isOverdue).length;
  double? get averagePercent =>
      StudentProjectModel.calculateAveragePercent(records);
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);
  static const Color _ivoryBg = Color(0xFFF7F9F5);

  final ProjectService _projectService = ProjectService();
  late final Stream<List<StudentProjectModel>> _projectsStream;
  final TextEditingController _searchCtrl = TextEditingController();

  String? _selectedBatchId;
  String? _selectedGroupId;
  _ProjectStatusFilter _statusFilter = _ProjectStatusFilter.all;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _projectsStream = _projectService.streamProjects();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatHumanDate(String dateKey) {
    final parsed = StudentProjectModel.parseDateKey(dateKey);
    if (parsed == null) return dateKey.trim().isNotEmpty ? dateKey : '-';
    return DateFormat('dd MMM yyyy').format(parsed);
  }

  String _fmtScore(double value) {
    return (value - value.truncateToDouble()).abs() < 0.01
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }

  List<_ProjectGroupSummary> _buildGroups(List<StudentProjectModel> projects) {
    final grouped = <String, List<StudentProjectModel>>{};
    for (final p in projects) {
      final key = p.projectGroupId.isNotEmpty ? p.projectGroupId : p.id;
      grouped.putIfAbsent(key, () => []).add(p);
    }

    final summaries = grouped.entries.map((e) {
      final rows = List<StudentProjectModel>.from(e.value)
        ..sort(StudentProjectModel.compareByRollThenName);
      final first = rows.first;
      final distinctBatches =
          rows.map((r) => r.batchName.trim()).where((b) => b.isNotEmpty).toSet();
      final batchLabel = distinctBatches.length == 1
          ? distinctBatches.first
          : (first.batchName.isNotEmpty ? first.batchName : 'Mixed Batches');
      return _ProjectGroupSummary(
        groupId: e.key,
        projectName: first.projectName,
        taskDescription: first.taskDescription,
        assignedDate: first.assignedDate,
        dueDate: first.dueDate,
        maxMarks: first.maxMarks,
        batchId: first.batchId,
        batchName: batchLabel,
        targetType: first.targetType,
        records: rows,
      );
    }).toList()
      ..sort((a, b) {
        final assignedCmp = b.assignedDate.compareTo(a.assignedDate);
        if (assignedCmp != 0) return assignedCmp;
        return a.projectName.toLowerCase().compareTo(b.projectName.toLowerCase());
      });

    return summaries;
  }

  Future<void> _openAssignOrEditProjectSheet({
    required AuthProvider auth,
    required AcademicProvider academic,
    required bool isAdmin,
    _ProjectGroupSummary? editGroup,
    StudentProjectModel? editSingleRecord,
  }) async {
    final isEdit = editGroup != null || editSingleRecord != null;
    final sample = editSingleRecord ?? editGroup?.records.first;

    final batches = List<BatchModel>.from(academic.batches)
      ..sort(
        (a, b) => a.batchName.toLowerCase().compareTo(b.batchName.toLowerCase()),
      );
    final activeStudents = academic.students
        .where((s) => s.status == 'active')
        .toList()
      ..sort(StudentModel.compareByRollNumber);

    final nameCtrl = TextEditingController(text: sample?.projectName ?? '');
    final taskCtrl = TextEditingController(text: sample?.taskDescription ?? '');
    final maxMarksCtrl = TextEditingController(
      text: sample != null ? _fmtScore(sample.maxMarks) : '100',
    );
    final formKey = GlobalKey<FormState>();

    DateTime assignedDate = StudentProjectModel.parseDateKey(
          sample?.assignedDate ?? '',
        ) ??
        DateTime.now();
    DateTime dueDate = StudentProjectModel.parseDateKey(
          sample?.dueDate ?? '',
        ) ??
        DateTime.now().add(const Duration(days: 7));

    String targetType = isEdit
        ? (sample?.targetType ?? 'batch')
        : 'batch';
    String? chosenBatchId =
        _selectedBatchId ?? (batches.isNotEmpty ? batches.first.batchId : null);
    String? chosenStudentId = activeStudents.isNotEmpty
        ? activeStudents.first.studentId
        : null;
    bool isSubmitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filteredStudentsForTarget = chosenBatchId == null
                ? activeStudents
                : activeStudents
                    .where((s) => s.batchId == chosenBatchId)
                    .toList();
            final effectiveStudentId = filteredStudentsForTarget.any(
              (s) => s.studentId == chosenStudentId,
            )
                ? chosenStudentId
                : (filteredStudentsForTarget.isNotEmpty
                    ? filteredStudentsForTarget.first.studentId
                    : null);
            final batchStudentCount = chosenBatchId == null
                ? 0
                : activeStudents
                    .where((s) => s.batchId == chosenBatchId)
                    .length;

            Future<void> pickDate({required bool isAssigned}) async {
              final initial = isAssigned ? assignedDate : dueDate;
              final picked = await showDatePicker(
                context: ctx,
                initialDate: initial,
                firstDate: DateTime(2024),
                lastDate: DateTime.now().add(const Duration(days: 730)),
                builder: (dCtx, child) => Theme(
                  data: Theme.of(dCtx).copyWith(
                    colorScheme: const ColorScheme.light(
                      primary: _forestGreen,
                      onPrimary: Colors.white,
                    ),
                  ),
                  child: child!,
                ),
              );
              if (picked == null) return;
              setSheetState(() {
                if (isAssigned) {
                  assignedDate = picked;
                  if (dueDate.isBefore(assignedDate)) {
                    dueDate = assignedDate;
                  }
                } else {
                  dueDate = picked;
                }
              });
            }

            Future<void> submit() async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              if (dueDate.isBefore(
                DateTime(assignedDate.year, assignedDate.month, assignedDate.day),
              )) {
                _showSnack(
                  'Submission due date cannot be earlier than the assigned date.',
                  isError: true,
                );
                return;
              }

              final maxMarks =
                  double.tryParse(maxMarksCtrl.text.trim()) ?? 100.0;
              final assignedKey =
                  StudentProjectModel.formatDateKey(assignedDate);
              final dueKey = StudentProjectModel.formatDateKey(dueDate);

              setSheetState(() => isSubmitting = true);
              try {
                if (isEdit) {
                  final ids = editSingleRecord != null
                      ? <String>[editSingleRecord.id]
                      : editGroup!.records.map((r) => r.id).toList();
                  await _projectService.updateProjectDetails(
                    projectDocIds: ids,
                    projectName: nameCtrl.text,
                    taskDescription: taskCtrl.text,
                    assignedDate: assignedKey,
                    dueDate: dueKey,
                    maxMarks: maxMarks,
                  );
                  if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                  _showSnack(
                    editSingleRecord != null
                        ? 'Updated project details for ${editSingleRecord.studentName}.'
                        : 'Updated project "${nameCtrl.text.trim()}" across ${ids.length} ${ids.length == 1 ? 'record' : 'records'}.',
                  );
                } else {
                  late final List<StudentModel> targets;
                  if (targetType == 'batch') {
                    if (chosenBatchId == null || chosenBatchId!.isEmpty) {
                      _showSnack('Please select a batch.', isError: true);
                      setSheetState(() => isSubmitting = false);
                      return;
                    }
                    targets = activeStudents
                        .where((s) => s.batchId == chosenBatchId)
                        .toList();
                    if (targets.isEmpty) {
                      _showSnack(
                        'Selected batch has no active students.',
                        isError: true,
                      );
                      setSheetState(() => isSubmitting = false);
                      return;
                    }
                  } else {
                    final matched = filteredStudentsForTarget.where(
                      (s) => s.studentId == effectiveStudentId,
                    );
                    if (matched.isEmpty) {
                      _showSnack('Please select a student.', isError: true);
                      setSheetState(() => isSubmitting = false);
                      return;
                    }
                    targets = [matched.first];
                  }

                  final user = auth.currentUser;
                  final newGroupId = await _projectService.assignProject(
                    projectName: nameCtrl.text,
                    taskDescription: taskCtrl.text,
                    assignedDate: assignedKey,
                    dueDate: dueKey,
                    maxMarks: maxMarks,
                    targetType: targetType,
                    targetStudents: targets,
                    assignedByUid: user?.uid ?? '',
                    assignedByName: user?.name.isNotEmpty == true
                        ? user!.name
                        : (isAdmin ? 'Administrator' : 'Teacher'),
                    assignedByRole: isAdmin ? 'admin' : 'teacher',
                  );

                  if (mounted) {
                    setState(() => _selectedGroupId = newGroupId);
                  }
                  if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                  _showSnack(
                    'Assigned "${nameCtrl.text.trim()}" to ${targets.length} ${targets.length == 1 ? 'student' : 'students'}.',
                  );
                }
              } catch (e) {
                _showSnack('Could not save project: $e', isError: true);
                if (sheetCtx.mounted) {
                  setSheetState(() => isSubmitting = false);
                }
              }
            }

            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Container(
                    margin: EdgeInsets.fromLTRB(12, 16, 12, 12 + bottomInset),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                      child: Form(
                        key: formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: _emeraldMint,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    isEdit
                                        ? Icons.edit_note_rounded
                                        : Icons.work_outline_rounded,
                                    color: _forestGreen,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isEdit
                                            ? 'Edit Project Assignment'
                                            : 'Assign New Project',
                                        style: GoogleFonts.outfit(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        editSingleRecord != null
                                            ? 'Student: ${editSingleRecord.studentName}'
                                            : (editGroup != null
                                                ? 'Updates ${editGroup.totalCount} assigned student records'
                                                : 'Assign to an entire Batch or Single Student'),
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: isSubmitting
                                      ? null
                                      : () => Navigator.pop(sheetCtx),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            if (!isEdit) ...[
                              Text(
                                'ASSIGN TARGET',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textSecondary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _buildSheetSegment(
                                        label: 'Entire Batch',
                                        icon: Icons.groups_rounded,
                                        selected: targetType == 'batch',
                                        onTap: () => setSheetState(
                                          () => targetType = 'batch',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: _buildSheetSegment(
                                        label: 'Single Student',
                                        icon: Icons.person_rounded,
                                        selected: targetType == 'student',
                                        onTap: () => setSheetState(
                                          () => targetType = 'student',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String?>(
                                key: ValueKey('assign_batch_$chosenBatchId'),
                                initialValue: batches.any(
                                  (b) => b.batchId == chosenBatchId,
                                )
                                    ? chosenBatchId
                                    : null,
                                isExpanded: true,
                                dropdownColor: Colors.white,
                                decoration: InputDecoration(
                                  labelText: targetType == 'batch'
                                      ? 'Select Batch *'
                                      : 'Filter by Batch (Optional)',
                                  prefixIcon: const Icon(
                                    Icons.auto_awesome_motion_rounded,
                                    color: _forestGreen,
                                    size: 19,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                items: [
                                  if (targetType == 'student')
                                    const DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text('All Active Batches'),
                                    ),
                                  ...batches.map(
                                    (b) => DropdownMenuItem<String?>(
                                      value: b.batchId,
                                      child: Text(
                                        b.batchNumber.isNotEmpty
                                            ? '${b.batchName} (${b.batchNumber})'
                                            : b.batchName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) => setSheetState(
                                  () => chosenBatchId = val,
                                ),
                              ),
                              if (targetType == 'batch') ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _emeraldMint,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.groups_rounded,
                                        size: 16,
                                        color: _forestGreen,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          batchStudentCount > 0
                                              ? 'Will assign to $batchStudentCount active students in Roll Number order.'
                                              : 'No active students found in selected batch.',
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: _forestGreen,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ] else ...[
                                const SizedBox(height: 12),
                                DropdownButtonFormField<String>(
                                  key: ValueKey(
                                    'assign_student_$effectiveStudentId',
                                  ),
                                  initialValue: effectiveStudentId,
                                  isExpanded: true,
                                  dropdownColor: Colors.white,
                                  decoration: InputDecoration(
                                    labelText: 'Select Student *',
                                    prefixIcon: const Icon(
                                      Icons.person_rounded,
                                      color: _forestGreen,
                                      size: 19,
                                    ),
                                    filled: true,
                                    fillColor: const Color(0xFFF8FAFC),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  items: filteredStudentsForTarget.map((s) {
                                    final rollPrefix = s.rollNumber.isNotEmpty
                                        ? '#${s.rollNumber} • '
                                        : '';
                                    final batchSuffix = s.batchName.isNotEmpty
                                        ? ' (${s.batchName})'
                                        : '';
                                    return DropdownMenuItem<String>(
                                      value: s.studentId,
                                      child: Text(
                                        '$rollPrefix${s.name}$batchSuffix',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) => setSheetState(
                                    () => chosenStudentId = val,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                            ],

                            TextFormField(
                              controller: nameCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: 'Project / Assignment Name *',
                                hintText:
                                    'e.g., Fiqh Research Paper, Tafseer Summary',
                                prefixIcon: const Icon(
                                  Icons.assignment_rounded,
                                  color: _forestGreen,
                                  size: 20,
                                ),
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Please enter the project name';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),

                            TextFormField(
                              controller: taskCtrl,
                              maxLines: 3,
                              minLines: 2,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: InputDecoration(
                                labelText: 'Task / Instructions',
                                hintText:
                                    'Detailed instructions of what students need to complete...',
                                alignLabelWithHint: true,
                                prefixIcon: const Padding(
                                  padding: EdgeInsets.only(bottom: 24),
                                  child: Icon(
                                    Icons.description_outlined,
                                    color: _forestGreen,
                                    size: 20,
                                  ),
                                ),
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            Row(
                              children: [
                                Expanded(
                                  child: _buildDatePickerBox(
                                    label: 'ASSIGNED DATE',
                                    dateText: DateFormat('dd MMM yyyy')
                                        .format(assignedDate),
                                    onTap: () => pickDate(isAssigned: true),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _buildDatePickerBox(
                                    label: 'SUBMISSION DUE',
                                    dateText: DateFormat('dd MMM yyyy')
                                        .format(dueDate),
                                    onTap: () => pickDate(isAssigned: false),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            TextFormField(
                              controller: maxMarksCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d{0,4}(\.\d{0,1})?$'),
                                ),
                              ],
                              decoration: InputDecoration(
                                labelText: 'Max Marks *',
                                hintText: '100',
                                prefixIcon: const Icon(
                                  Icons.workspace_premium_outlined,
                                  color: _forestGreen,
                                  size: 20,
                                ),
                                suffixText: 'marks',
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              validator: (val) {
                                final parsed =
                                    double.tryParse((val ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter valid max marks (> 0)';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 18),

                            ElevatedButton.icon(
                              onPressed: isSubmitting ? null : submit,
                              icon: isSubmitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                isEdit
                                    ? 'Save Changes'
                                    : (targetType == 'batch'
                                        ? 'Assign to Batch'
                                        : 'Assign to Student'),
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _forestGreen,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    taskCtrl.dispose();
    maxMarksCtrl.dispose();
  }

  Future<void> _openEvaluateSheet({
    required StudentProjectModel project,
    required AuthProvider auth,
    required bool isAdmin,
  }) async {
    final marksCtrl = TextEditingController(
      text: project.marksObtained != null
          ? _fmtScore(project.marksObtained!)
          : '',
    );
    final remarksCtrl = TextEditingController(text: project.remarks);
    final formKey = GlobalKey<FormState>();

    String selectedStatus = project.isPending
        ? StudentProjectModel.statusEvaluated
        : project.status;
    DateTime submittedDate = StudentProjectModel.parseDateKey(
          project.submittedDate,
        ) ??
        DateTime.now();
    bool isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final parsedMarks = double.tryParse(marksCtrl.text.trim());
            final pct = (parsedMarks != null && project.maxMarks > 0)
                ? ((parsedMarks / project.maxMarks) * 100.0).clamp(0.0, 100.0)
                : null;

            Future<void> pickSubmittedDate() async {
              final picked = await showDatePicker(
                context: ctx,
                initialDate: submittedDate,
                firstDate: DateTime(2024),
                lastDate: DateTime.now().add(const Duration(days: 365)),
                builder: (dCtx, child) => Theme(
                  data: Theme.of(dCtx).copyWith(
                    colorScheme: const ColorScheme.light(
                      primary: _forestGreen,
                      onPrimary: Colors.white,
                    ),
                  ),
                  child: child!,
                ),
              );
              if (picked == null) return;
              setSheetState(() => submittedDate = picked);
            }

            Future<void> save() async {
              if (selectedStatus == StudentProjectModel.statusEvaluated) {
                if (!(formKey.currentState?.validate() ?? false)) return;
              }
              setSheetState(() => isSaving = true);
              try {
                final user = auth.currentUser;
                await _projectService.evaluateProject(
                  project: project,
                  status: selectedStatus,
                  marksObtained:
                      selectedStatus == StudentProjectModel.statusEvaluated
                          ? double.tryParse(marksCtrl.text.trim())
                          : null,
                  maxMarks: project.maxMarks,
                  submittedDate: StudentProjectModel.formatDateKey(submittedDate),
                  remarks: remarksCtrl.text,
                  evaluatedByUid: user?.uid ?? '',
                  evaluatedByName: user?.name.isNotEmpty == true
                      ? user!.name
                      : (isAdmin ? 'Administrator' : 'Teacher'),
                );
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                _showSnack(
                  'Saved ${selectedStatus.toLowerCase()} status for ${project.studentName}.',
                );
              } catch (e) {
                _showSnack('Failed to save evaluation: $e', isError: true);
                if (sheetCtx.mounted) setSheetState(() => isSaving = false);
              }
            }

            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Container(
                    margin: EdgeInsets.fromLTRB(12, 16, 12, 12 + bottomInset),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: SingleChildScrollView(
                      child: Form(
                        key: formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: _emeraldMint,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.grading_rounded,
                                    color: _forestGreen,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Evaluate Project',
                                        style: GoogleFonts.outfit(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        '${project.rollNumber.isNotEmpty ? '#${project.rollNumber} • ' : ''}${project.studentName} • ${project.projectName}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: isSaving
                                      ? null
                                      : () => Navigator.pop(sheetCtx),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ],
                            ),
                            if (project.submissionNote.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: Text(
                                  'Student Submission Note: ${project.submissionNote}',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFF1E40AF),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Text(
                              'PROJECT STATUS',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textSecondary,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: const [
                                StudentProjectModel.statusEvaluated,
                                StudentProjectModel.statusSubmitted,
                                StudentProjectModel.statusPending,
                              ].map((status) {
                                final active = selectedStatus == status;
                                return ChoiceChip(
                                  label: Text(status),
                                  selected: active,
                                  selectedColor: _emeraldMint,
                                  labelStyle: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: active
                                        ? _forestGreen
                                        : AppTheme.textSecondary,
                                  ),
                                  side: BorderSide(
                                    color: active
                                        ? _forestGreen
                                        : AppTheme.borderLight,
                                  ),
                                  onSelected: (_) {
                                    setSheetState(() => selectedStatus = status);
                                  },
                                );
                              }).toList(),
                            ),
                            if (selectedStatus !=
                                StudentProjectModel.statusPending) ...[
                              const SizedBox(height: 12),
                              _buildDatePickerBox(
                                label: 'SUBMISSION DATE',
                                dateText: DateFormat('dd MMM yyyy')
                                    .format(submittedDate),
                                onTap: pickSubmittedDate,
                              ),
                            ],
                            if (selectedStatus ==
                                StudentProjectModel.statusEvaluated) ...[
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: marksCtrl,
                                autofocus: true,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'^\d{0,4}(\.\d{0,1})?$'),
                                  ),
                                ],
                                onChanged: (_) => setSheetState(() {}),
                                decoration: InputDecoration(
                                  labelText:
                                      'Marks Obtained (out of ${_fmtScore(project.maxMarks)}) *',
                                  prefixIcon: const Icon(
                                    Icons.grade_rounded,
                                    color: _forestGreen,
                                    size: 20,
                                  ),
                                  suffixText:
                                      '/ ${_fmtScore(project.maxMarks)}',
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                validator: (val) {
                                  final parsed =
                                      double.tryParse((val ?? '').trim());
                                  if (parsed == null) {
                                    return 'Enter marks obtained';
                                  }
                                  if (parsed < 0 || parsed > project.maxMarks) {
                                    return 'Must be between 0 and ${_fmtScore(project.maxMarks)}';
                                  }
                                  return null;
                                },
                              ),
                              if (pct != null) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _emeraldMint,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Calculated Score',
                                        style: GoogleFonts.inter(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: _forestGreen,
                                        ),
                                      ),
                                      Text(
                                        '${pct.toStringAsFixed(1)}%',
                                        style: GoogleFonts.outfit(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: _forestGreen,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: remarksCtrl,
                              maxLines: 2,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: InputDecoration(
                                labelText: 'Teacher / Admin Remarks (Optional)',
                                hintText:
                                    'Add feedback on presentation, accuracy, effort...',
                                prefixIcon: const Icon(
                                  Icons.comment_outlined,
                                  color: _forestGreen,
                                  size: 20,
                                ),
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            ElevatedButton.icon(
                              onPressed: isSaving ? null : save,
                              icon: isSaving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                'Save Evaluation',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _forestGreen,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    marksCtrl.dispose();
    remarksCtrl.dispose();
  }

  Future<void> _openPdfExportSheet({
    required List<StudentProjectModel> allProjects,
    required List<_ProjectGroupSummary> groups,
    required List<StudentModel> activeStudents,
    _ProjectGroupSummary? initialGroup,
  }) async {
    if (allProjects.isEmpty) {
      _showSnack('No projects assigned yet to export.', isError: true);
      return;
    }

    bool perStudentMode = false;
    String selectedGroupId = initialGroup?.groupId ??
        (_selectedGroupId != null &&
                groups.any((g) => g.groupId == _selectedGroupId)
            ? _selectedGroupId!
            : groups.first.groupId);

    final studentsWithProjects = activeStudents
        .where((s) => allProjects.any((p) => p.studentId == s.studentId))
        .toList();
    String? selectedStudentId = studentsWithProjects.isNotEmpty
        ? studentsWithProjects.first.studentId
        : null;
    bool isExporting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final group = groups.firstWhere(
              (g) => g.groupId == selectedGroupId,
              orElse: () => groups.first,
            );
            final studentObj = studentsWithProjects
                .where((s) => s.studentId == selectedStudentId)
                .firstOrNull;

            Future<void> export({required bool downloadOrShare}) async {
              setSheetState(() => isExporting = true);
              try {
                late final Uint8List bytes;
                late final String fileName;

                if (!perStudentMode) {
                  bytes = await ProjectReportPdfService.generateProjectBatchPdf(
                    projectName: group.projectName,
                    taskDescription: group.taskDescription,
                    batchLabel: group.batchName,
                    assignedDate: group.assignedDate,
                    dueDate: group.dueDate,
                    maxMarks: group.maxMarks,
                    records: group.records,
                  );
                  fileName = ProjectReportPdfService.buildProjectFileName(
                    projectName: group.projectName,
                    batchName: group.batchName,
                  );
                } else {
                  if (studentObj == null) {
                    _showSnack('Select a student to export.', isError: true);
                    setSheetState(() => isExporting = false);
                    return;
                  }
                  final studentRecords = allProjects
                      .where((p) => p.studentId == studentObj.studentId)
                      .toList();
                  bytes =
                      await ProjectReportPdfService.generateStudentProjectsPdf(
                    student: studentObj,
                    projects: studentRecords,
                  );
                  fileName =
                      ProjectReportPdfService.buildStudentProjectsFileName(
                    studentObj,
                  );
                }

                await PdfCommonUtils.dispatchPdf(
                  bytes: bytes,
                  fileName: fileName,
                  format: PdfPageFormat.a4,
                  downloadOrShare: downloadOrShare,
                );
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                _showSnack('Project report ready: $fileName');
              } catch (e) {
                _showSnack('Could not export PDF: $e', isError: true);
                if (sheetCtx.mounted) setSheetState(() => isExporting = false);
              }
            }

            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Container(
                    margin: EdgeInsets.fromLTRB(12, 16, 12, 12 + bottomInset),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _emeraldMint,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.picture_as_pdf_rounded,
                                  color: _forestGreen,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Project Report PDF',
                                      style: GoogleFonts.outfit(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Export per Project / Batch or per Student',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: isExporting
                                    ? null
                                    : () => Navigator.pop(sheetCtx),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _buildSheetSegment(
                                    label: 'Per Project / Batch',
                                    icon: Icons.folder_shared_outlined,
                                    selected: !perStudentMode,
                                    onTap: () => setSheetState(
                                      () => perStudentMode = false,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: _buildSheetSegment(
                                    label: 'Per Student',
                                    icon: Icons.person_outline_rounded,
                                    selected: perStudentMode,
                                    onTap: () => setSheetState(
                                      () => perStudentMode = true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (!perStudentMode) ...[
                            DropdownButtonFormField<String>(
                              key: ValueKey('pdf_group_$selectedGroupId'),
                              initialValue: selectedGroupId,
                              isExpanded: true,
                              dropdownColor: Colors.white,
                              decoration: InputDecoration(
                                labelText: 'Select Project / Batch',
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              items: groups.map((g) {
                                return DropdownMenuItem<String>(
                                  value: g.groupId,
                                  child: Text(
                                    '${g.projectName} • ${g.batchName} (${g.totalCount})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setSheetState(() => selectedGroupId = val);
                                }
                              },
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _emeraldMint,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Assigned: ${group.totalCount} | Submitted: ${group.submittedOrGradedCount} | Evaluated: ${group.evaluatedCount} | Avg: ${group.averagePercent != null ? '${group.averagePercent!.toStringAsFixed(1)}%' : 'N/A'}',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _forestGreen,
                                ),
                              ),
                            ),
                          ] else ...[
                            DropdownButtonFormField<String>(
                              key: ValueKey('pdf_student_$selectedStudentId'),
                              initialValue: selectedStudentId,
                              isExpanded: true,
                              dropdownColor: Colors.white,
                              decoration: InputDecoration(
                                labelText: 'Select Student',
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              items: studentsWithProjects.map((s) {
                                final prefix = s.rollNumber.isNotEmpty
                                    ? '#${s.rollNumber} • '
                                    : '';
                                return DropdownMenuItem<String>(
                                  value: s.studentId,
                                  child: Text(
                                    '$prefix${s.name} (${s.batchName})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) =>
                                  setSheetState(() => selectedStudentId = val),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: isExporting
                                      ? null
                                      : () => export(downloadOrShare: true),
                                  icon: const Icon(
                                    kIsWeb
                                        ? Icons.download_rounded
                                        : Icons.share_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    kIsWeb ? 'Download PDF' : 'Share / Save',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _forestGreen,
                                    side: const BorderSide(
                                      color: _forestGreen,
                                      width: 1.4,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: isExporting
                                      ? null
                                      : () => export(downloadOrShare: false),
                                  icon: isExporting
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.print_rounded,
                                          size: 18,
                                        ),
                                  label: Text(
                                    kIsWeb ? 'Print / PDF' : 'Preview & Save',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _forestGreen,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    elevation: 0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteGroup(_ProjectGroupSummary group) async {
    final confirmed = await _showDeleteDialog(
      title: 'Delete Entire Project?',
      message:
          'Remove "${group.projectName}" for all ${group.totalCount} assigned ${group.totalCount == 1 ? 'student' : 'students'}? This cannot be undone.',
    );
    if (confirmed != true) return;
    await _projectService.deleteProjectGroup(group.records.map((r) => r.id));
    if (!mounted) return;
    if (_selectedGroupId == group.groupId) {
      setState(() => _selectedGroupId = null);
    }
    _showSnack('Deleted project "${group.projectName}".');
  }

  Future<void> _confirmDeleteSingle(StudentProjectModel project) async {
    final confirmed = await _showDeleteDialog(
      title: 'Remove Student Project?',
      message:
          'Remove "${project.projectName}" for ${project.studentName}? This cannot be undone.',
    );
    if (confirmed != true) return;
    await _projectService.deleteProjectRecord(project.id);
    if (!mounted) return;
    _showSnack('Removed "${project.projectName}" for ${project.studentName}.');
  }

  Future<bool?> _showDeleteDialog({
    required String title,
    required String message,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          title,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          message,
          style: GoogleFonts.inter(fontSize: 13.5, color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.danger : _forestGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final academic = Provider.of<AcademicProvider>(context);
    final isAdmin = widget.isAdminMode || (auth.currentUser?.isAdmin ?? false);

    final batches = List<BatchModel>.from(academic.batches)
      ..sort(
        (a, b) => a.batchName.toLowerCase().compareTo(b.batchName.toLowerCase()),
      );
    final activeStudents = academic.students
        .where((s) => s.status == 'active')
        .toList()
      ..sort(StudentModel.compareByRollNumber);

    final body = Container(
      color: _ivoryBg,
      child: StreamBuilder<List<StudentProjectModel>>(
        stream: _projectsStream,
        builder: (context, snapshot) {
          final allProjects = snapshot.data ?? const [];

          // Apply Batch filter first so group picker stays consistent
          final batchFiltered = (_selectedBatchId == null ||
                  _selectedBatchId!.isEmpty)
              ? allProjects
              : allProjects.where((p) => p.batchId == _selectedBatchId).toList();
          final groups = _buildGroups(batchFiltered);

          final activeGroupId =
              (_selectedGroupId != null &&
                      groups.any((g) => g.groupId == _selectedGroupId))
                  ? _selectedGroupId
                  : null;

          final visibleRecords = batchFiltered.where((p) {
            if (activeGroupId != null && p.projectGroupId != activeGroupId) {
              return false;
            }
            switch (_statusFilter) {
              case _ProjectStatusFilter.pending:
                if (!p.isPending) return false;
                break;
              case _ProjectStatusFilter.overdue:
                if (!p.isOverdue) return false;
                break;
              case _ProjectStatusFilter.submitted:
                if (!p.isSubmitted) return false;
                break;
              case _ProjectStatusFilter.evaluated:
                if (!p.isEvaluated) return false;
                break;
              case _ProjectStatusFilter.all:
                break;
            }
            if (_searchQuery.trim().isNotEmpty) {
              final q = _searchQuery.trim().toLowerCase();
              final hit = p.studentName.toLowerCase().contains(q) ||
                  p.rollNumber.toLowerCase().contains(q) ||
                  p.projectName.toLowerCase().contains(q) ||
                  p.batchName.toLowerCase().contains(q);
              if (!hit) return false;
            }
            return true;
          }).toList()
            ..sort((a, b) {
              if (activeGroupId != null) {
                return StudentProjectModel.compareByRollThenName(a, b);
              }
              final assignedCmp = b.assignedDate.compareTo(a.assignedDate);
              if (assignedCmp != 0) return assignedCmp;
              return StudentProjectModel.compareByRollThenName(a, b);
            });

          return LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final isMobile = width < 640;
              final hPad = width < 380 ? 12.0 : (isMobile ? 16.0 : 24.0);

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  16,
                  hPad,
                  isMobile ? 104 : 36,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeroCard(
                          isAdmin: isAdmin,
                          isMobile: isMobile,
                          allProjects: allProjects,
                          groups: groups,
                          activeStudents: activeStudents,
                          auth: auth,
                          academic: academic,
                        ),
                        const SizedBox(height: 16),
                        _buildFilterCard(
                          batches: batches,
                          groups: groups,
                          activeGroupId: activeGroupId,
                          isMobile: isMobile,
                        ),
                        const SizedBox(height: 16),
                        if (snapshot.connectionState == ConnectionState.waiting &&
                            allProjects.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: _forestGreen,
                              ),
                            ),
                          )
                        else if (groups.isEmpty)
                          _buildEmptyStateCard(
                            onAssign: () => _openAssignOrEditProjectSheet(
                              auth: auth,
                              academic: academic,
                              isAdmin: isAdmin,
                            ),
                          )
                        else ...[
                          _buildProjectGroupsStrip(
                            groups: groups,
                            activeGroupId: activeGroupId,
                            allProjects: allProjects,
                            activeStudents: activeStudents,
                            auth: auth,
                            academic: academic,
                            isAdmin: isAdmin,
                          ),
                          const SizedBox(height: 18),
                          _buildTrackingSectionHeader(
                            count: visibleRecords.length,
                            activeGroupId: activeGroupId,
                            groups: groups,
                          ),
                          const SizedBox(height: 10),
                          if (visibleRecords.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppTheme.borderLight),
                              ),
                              child: Text(
                                'No student project submissions match your selected filters.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            )
                          else
                            ...visibleRecords.map(
                              (p) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _buildStudentProjectCard(
                                  project: p,
                                  auth: auth,
                                  academic: academic,
                                  isAdmin: isAdmin,
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );

    if (isAdmin) {
      return AdminShellScreen(
        title: 'Projects & Assignments',
        activeRoute: AppRoutes.adminProjects,
        child: body,
      );
    }

    return TeacherShellScreen(
      title: 'Projects & Assignments',
      activeRoute: AppRoutes.teacherProjects,
      showBackButton: Navigator.canPop(context),
      child: body,
    );
  }

  Widget _buildHeroCard({
    required bool isAdmin,
    required bool isMobile,
    required List<StudentProjectModel> allProjects,
    required List<_ProjectGroupSummary> groups,
    required List<StudentModel> activeStudents,
    required AuthProvider auth,
    required AcademicProvider academic,
  }) {
    final pendingCount = allProjects.where((p) => p.isPending).length;
    final submittedCount = allProjects.where((p) => p.isSubmitted).length;
    final evaluatedCount = allProjects.where((p) => p.isEvaluated).length;

    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF17381D),
            Color(0xFF1D4225),
            Color(0xFF112F1C),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF112F1C).withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: const Icon(
                  Icons.work_outline_rounded,
                  color: Color(0xFFA7F3D0),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAdmin
                          ? 'ADMIN PROJECT CONSOLE'
                          : 'MUDARRIS PROJECT CONSOLE',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: const Color(0xFFFDE68A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Projects & Assignments',
                      style: GoogleFonts.outfit(
                        fontSize: isMobile ? 19 : 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Assign tasks, track submissions, grade out of max marks & export PDF reports',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFFD1FAE5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildHeroStatPill('${allProjects.length} Total Tasks'),
              _buildHeroStatPill('$pendingCount Pending'),
              _buildHeroStatPill('$submittedCount Submitted'),
              _buildHeroStatPill('$evaluatedCount Evaluated'),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: () => _openAssignOrEditProjectSheet(
                  auth: auth,
                  academic: academic,
                  isAdmin: isAdmin,
                ),
                icon: const Icon(Icons.add_task_rounded, size: 18),
                label: Text(
                  'Assign Project',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _forestGreen,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _openPdfExportSheet(
                  allProjects: allProjects,
                  groups: groups,
                  activeStudents: activeStudents,
                ),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: Text(
                  'Download / Print Project Report PDF',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStatPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildFilterCard({
    required List<BatchModel> batches,
    required List<_ProjectGroupSummary> groups,
    required String? activeGroupId,
    required bool isMobile,
  }) {
    final validBatch = batches.any((b) => b.batchId == _selectedBatchId)
        ? _selectedBatchId
        : null;

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isMobile) ...[
            _buildBatchFilterDropdown(batches, validBatch),
            const SizedBox(height: 10),
            _buildGroupFilterDropdown(groups, activeGroupId),
          ] else
            Row(
              children: [
                Expanded(child: _buildBatchFilterDropdown(batches, validBatch)),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildGroupFilterDropdown(groups, activeGroupId),
                ),
              ],
            ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (val) => setState(() => _searchQuery = val),
            decoration: InputDecoration(
              hintText: 'Search student name, roll no, or project title...',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: _forestGreen,
                size: 20,
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 11,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.borderLight),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.borderLight),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _ProjectStatusFilter.values.map((f) {
                final selected = _statusFilter == f;
                final label = switch (f) {
                  _ProjectStatusFilter.all => 'All',
                  _ProjectStatusFilter.pending => 'Pending',
                  _ProjectStatusFilter.overdue => 'Overdue',
                  _ProjectStatusFilter.submitted => 'Submitted',
                  _ProjectStatusFilter.evaluated => 'Evaluated',
                };
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    selectedColor: _emeraldMint,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? _forestGreen : AppTheme.textSecondary,
                    ),
                    side: BorderSide(
                      color: selected ? _forestGreen : AppTheme.borderLight,
                    ),
                    onSelected: (_) => setState(() => _statusFilter = f),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBatchFilterDropdown(
    List<BatchModel> batches,
    String? validBatch,
  ) {
    return DropdownButtonFormField<String?>(
      key: ValueKey('proj_filter_batch_$validBatch'),
      initialValue: validBatch,
      isExpanded: true,
      dropdownColor: Colors.white,
      decoration: InputDecoration(
        labelText: 'Filter by Batch',
        prefixIcon: const Icon(
          Icons.auto_awesome_motion_rounded,
          color: _forestGreen,
          size: 19,
        ),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.borderLight),
        ),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('All Batches'),
        ),
        ...batches.map(
          (b) => DropdownMenuItem<String?>(
            value: b.batchId,
            child: Text(
              b.batchNumber.isNotEmpty
                  ? '${b.batchName} (${b.batchNumber})'
                  : b.batchName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: (val) => setState(() {
        _selectedBatchId = val;
        _selectedGroupId = null;
      }),
    );
  }

  Widget _buildGroupFilterDropdown(
    List<_ProjectGroupSummary> groups,
    String? activeGroupId,
  ) {
    return DropdownButtonFormField<String?>(
      key: ValueKey('proj_filter_group_$activeGroupId'),
      initialValue: activeGroupId,
      isExpanded: true,
      dropdownColor: Colors.white,
      decoration: InputDecoration(
        labelText: 'Filter by Project Title',
        prefixIcon: const Icon(
          Icons.assignment_outlined,
          color: _forestGreen,
          size: 19,
        ),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.borderLight),
        ),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('All Assigned Projects'),
        ),
        ...groups.map(
          (g) => DropdownMenuItem<String?>(
            value: g.groupId,
            child: Text(
              '${g.projectName} (${g.batchName})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: (val) => setState(() => _selectedGroupId = val),
    );
  }

  Widget _buildProjectGroupsStrip({
    required List<_ProjectGroupSummary> groups,
    required String? activeGroupId,
    required List<StudentProjectModel> allProjects,
    required List<StudentModel> activeStudents,
    required AuthProvider auth,
    required AcademicProvider academic,
    required bool isAdmin,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'ASSIGNED PROJECTS OVERVIEW (${groups.length})',
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.textSecondary,
                letterSpacing: 0.7,
              ),
            ),
            if (activeGroupId != null)
              TextButton(
                onPressed: () => setState(() => _selectedGroupId = null),
                child: Text(
                  'Show All Projects',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _forestGreen,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 176,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: groups.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final g = groups[index];
              final isSelected = activeGroupId == g.groupId;
              final progress = g.totalCount > 0
                  ? g.submittedOrGradedCount / g.totalCount
                  : 0.0;
              return InkWell(
                onTap: () => setState(() {
                  _selectedGroupId = isSelected ? null : g.groupId;
                }),
                borderRadius: BorderRadius.circular(20),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 286,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFF3FAF4) : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected ? _forestGreen : AppTheme.borderLight,
                      width: isSelected ? 1.6 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _emeraldMint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              g.targetType == 'student'
                                  ? 'Single Student'
                                  : g.batchName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: _forestGreen,
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(
                              Icons.picture_as_pdf_rounded,
                              size: 17,
                              color: _forestGreen,
                            ),
                            tooltip: 'Export PDF Report',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _openPdfExportSheet(
                              allProjects: allProjects,
                              groups: groups,
                              activeStudents: activeStudents,
                              initialGroup: g,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 17,
                              color: AppTheme.textSecondary,
                            ),
                            tooltip: 'Edit Project',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _openAssignOrEditProjectSheet(
                              auth: auth,
                              academic: academic,
                              isAdmin: isAdmin,
                              editGroup: g,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 17,
                              color: AppTheme.danger,
                            ),
                            tooltip: 'Delete Project',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _confirmDeleteGroup(g),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        g.projectName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Due: ${_formatHumanDate(g.dueDate)} • Max: ${_fmtScore(g.maxMarks)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: g.overdueCount > 0
                              ? AppTheme.danger
                              : AppTheme.textSecondary,
                          fontWeight: g.overdueCount > 0
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${g.submittedOrGradedCount}/${g.totalCount} submitted • ${g.evaluatedCount} graded',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          Text(
                            g.averagePercent != null
                                ? 'Avg ${g.averagePercent!.toStringAsFixed(0)}%'
                                : 'No grades',
                            style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: _forestGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: const Color(0xFFE8EEF2),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            _forestGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTrackingSectionHeader({
    required int count,
    required String? activeGroupId,
    required List<_ProjectGroupSummary> groups,
  }) {
    final activeGroup = activeGroupId == null
        ? null
        : groups.where((g) => g.groupId == activeGroupId).firstOrNull;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            activeGroup != null
                ? 'STUDENT SUBMISSIONS • ${activeGroup.projectName.toUpperCase()} ($count)'
                : 'STUDENT SUBMISSIONS & GRADING ($count)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textSecondary,
              letterSpacing: 0.7,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentProjectCard({
    required StudentProjectModel project,
    required AuthProvider auth,
    required AcademicProvider academic,
    required bool isAdmin,
  }) {
    late final Color statusBg;
    late final Color statusFg;
    late final String statusText;

    if (project.isEvaluated) {
      statusBg = const Color(0xFFD1FAE5);
      statusFg = const Color(0xFF065F46);
      statusText = 'Evaluated';
    } else if (project.isSubmitted) {
      statusBg = const Color(0xFFE0F2FE);
      statusFg = const Color(0xFF0369A1);
      statusText = 'Submitted';
    } else if (project.isOverdue) {
      statusBg = const Color(0xFFFEE2E2);
      statusFg = const Color(0xFFB91C1C);
      statusText = 'Overdue';
    } else {
      statusBg = const Color(0xFFFEF3C7);
      statusFg = const Color(0xFF92400E);
      statusText = 'Pending';
    }

    final pct = project.percentage;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: project.isOverdue
              ? const Color(0xFFFECACA)
              : AppTheme.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _emeraldMint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  project.rollNumber.isNotEmpty ? '#${project.rollNumber}' : 'ST',
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: _forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          project.studentName,
                          style: GoogleFonts.outfit(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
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
                            statusText,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: statusFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${project.projectName}${project.batchName.isNotEmpty ? ' • ${project.batchName}' : ''}',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _forestGreen,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: AppTheme.textSecondary,
                ),
                tooltip: 'Edit Record',
                visualDensity: VisualDensity.compact,
                onPressed: () => _openAssignOrEditProjectSheet(
                  auth: auth,
                  academic: academic,
                  isAdmin: isAdmin,
                  editSingleRecord: project,
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: AppTheme.danger,
                ),
                tooltip: 'Delete Record',
                visualDensity: VisualDensity.compact,
                onPressed: () => _confirmDeleteSingle(project),
              ),
            ],
          ),
          if (project.taskDescription.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              project.taskDescription,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _buildMetaTag(
                Icons.calendar_today_rounded,
                'Assigned: ${_formatHumanDate(project.assignedDate)}',
              ),
              _buildMetaTag(
                Icons.event_available_rounded,
                'Due: ${_formatHumanDate(project.dueDate)}',
                isWarn: project.isOverdue,
              ),
              if (project.submittedDate.isNotEmpty)
                _buildMetaTag(
                  Icons.upload_file_rounded,
                  'Submitted: ${_formatHumanDate(project.submittedDate)}',
                ),
            ],
          ),
          if (project.submissionNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Student Note: ${project.submissionNote}',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF0369A1),
              ),
            ),
          ],
          if (project.isEvaluated && project.marksObtained != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _emeraldMint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.workspace_premium_rounded,
                    size: 18,
                    color: _forestGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Score: ${_fmtScore(project.marksObtained!)} / ${_fmtScore(project.maxMarks)} (${pct!.toStringAsFixed(1)}% • Grade ${project.grade})',
                      style: GoogleFonts.outfit(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: _forestGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (project.remarks.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Remarks: ${project.remarks}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (project.isPending)
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await _projectService.markAsSubmitted(project: project);
                      _showSnack(
                        'Marked "${project.projectName}" as Submitted for ${project.studentName}.',
                      );
                    } catch (e) {
                      _showSnack('Failed to mark submitted: $e', isError: true);
                    }
                  },
                  icon: const Icon(Icons.task_alt_rounded, size: 16),
                  label: Text(
                    'Mark Submitted',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0369A1),
                    side: const BorderSide(color: Color(0xFF0369A1)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ElevatedButton.icon(
                onPressed: () => _openEvaluateSheet(
                  project: project,
                  auth: auth,
                  isAdmin: isAdmin,
                ),
                icon: const Icon(Icons.grading_rounded, size: 16),
                label: Text(
                  project.isEvaluated
                      ? 'Update Mark & Remarks'
                      : 'Evaluate / Add Mark',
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
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetaTag(IconData icon, String text, {bool isWarn = false}) {
    final color = isWarn ? AppTheme.danger : AppTheme.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: isWarn ? FontWeight.w700 : FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildSheetSegment({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? _forestGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDatePickerBox({
    required String label,
    required String dateText,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 16,
              color: _forestGreen,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  Text(
                    dateText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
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

  Widget _buildEmptyStateCard({required VoidCallback onAssign}) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: _emeraldMint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.work_outline_rounded,
              size: 32,
              color: _forestGreen,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No Projects Assigned Yet',
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Create an assignment for a batch or an individual student to start tracking submissions and grades.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onAssign,
            icon: const Icon(Icons.add_task_rounded, size: 18),
            label: const Text('Assign First Project'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _forestGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }
}
