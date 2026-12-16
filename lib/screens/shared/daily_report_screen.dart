import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../models/batch_model.dart';
import '../../models/student_daily_report_model.dart';
import '../../models/student_model.dart';
import '../../models/student_weekly_sulook_model.dart';
import '../../providers/academic_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/daily_report_service.dart';
import '../admin/admin_shell_screen.dart';
import '../teacher/teacher_shell_screen.dart';
import '../../widgets/daily_report_pdf_sheet.dart';
import 'widgets/daily_report_batch_entry.dart';

/// Shared Admin & Teacher **Daily Report & Weekly Sulook** screen featuring:
/// - Fast single-screen Batch Student List Daily Report entry (`Jama'th`,
///   `Haddad & Thasbeeh`, `Qira'th`, and `Class Performance` marks out of 100)
///   with animated circular status buttons & batch save
/// - Dedicated Weekly Sulook evaluation tab (mark out of 100)
/// - Real-time Firestore report feed with Edit & Delete CRUD
class DailyReportScreen extends StatefulWidget {
  final bool isAdminMode;

  const DailyReportScreen({super.key, this.isAdminMode = false});

  @override
  State<DailyReportScreen> createState() => _DailyReportScreenState();
}

enum _ReportSectionMode { daily, weeklySulook }

class _DailyReportScreenState extends State<DailyReportScreen> {
  final DailyReportService _reportService = DailyReportService();
  final ScrollController _scrollController = ScrollController();

  // Mode toggle: Daily Report (4-step wizard) vs Weekly Sulook
  _ReportSectionMode _mode = _ReportSectionMode.daily;

  // Date & Week context
  DateTime _selectedDate = DateTime.now();
  DateTime _selectedWeekEnd = _resolveWeekEnd(DateTime.now());

  // Batch & Student selection
  String? _selectedBatchId; // null => All Active Batches
  String? _selectedStudentId;

  // Section toggles kept across students during the session (all ON by default)
  final Set<DailyReportSection> _enabledSections = {
    ...DailyReportSection.values,
  };
  // Active sections when editing an existing report via Submitted Daily Reports
  final Set<DailyReportSection> _editSections = {
    ...DailyReportSection.values,
  };

  // Wizard step state
  int _currentStep = 0;
  bool _movingForward = true;
  Timer? _autoAdvanceTimer;
  String? _jamathChoice;
  String? _haddadChoice;
  String? _qirathChoice;

  // Class performance form (used only when Class Performance is the active step)
  final GlobalKey<FormState> _dailyStep4FormKey = GlobalKey<FormState>();
  final TextEditingController _activeCtrl = TextEditingController();
  final TextEditingController _disciplineCtrl = TextEditingController();
  final TextEditingController _previousLessonCtrl = TextEditingController();
  String _editingDailyRemarks = '';

  // Weekly Sulook form (out of 100)
  final GlobalKey<FormState> _weeklyFormKey = GlobalKey<FormState>();
  final TextEditingController _sulookScoreCtrl = TextEditingController();
  final TextEditingController _weeklyRemarksCtrl = TextEditingController();

  // Editing tracking + filter controls
  String? _editingDailyId;
  String? _editingWeeklyId;
  bool _filterReportsBySelectedDate = true;
  bool _isSavingDaily = false;
  bool _isSavingWeekly = false;

  // Fast Batch Student List entry state
  DailyReportSection _selectedBatchSection = DailyReportSection.jamath;
  final Map<DailyReportSection, Map<String, String>> _batchRoutineSelections = {};
  final Map<String, DailyClassScoreControllers> _batchClassControllers = {};
  bool _isSavingBatch = false;

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);
  static const Color _ivoryBg = Color(0xFFF7F9F6);

  static DateTime _resolveWeekEnd(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final diffToSunday = DateTime.sunday - normalized.weekday;
    return normalized.add(Duration(days: diffToSunday));
  }

  String _formatDateKey(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  String _formatWeekLabel(DateTime weekEnd) {
    final weekStart = weekEnd.subtract(const Duration(days: 6));
    return '${DateFormat('dd MMM').format(weekStart)} - ${DateFormat('dd MMM yyyy').format(weekEnd)}';
  }

  // Cached Firestore streams to avoid re-subscribing listeners on every setState
  late final Stream<List<StudentDailyReportModel>> _dailyReportsStream;
  late final Stream<List<StudentWeeklySulookModel>> _weeklySulookStream;

  @override
  void initState() {
    super.initState();
    _dailyReportsStream = _reportService.streamDailyReports();
    _weeklySulookStream = _reportService.streamWeeklySulookReports();
    _activeCtrl.addListener(_onScoreChanged);
    _disciplineCtrl.addListener(_onScoreChanged);
    _previousLessonCtrl.addListener(_onScoreChanged);
    _sulookScoreCtrl.addListener(_onScoreChanged);
  }

  void _onScoreChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    _scrollController.dispose();
    _activeCtrl.dispose();
    _disciplineCtrl.dispose();
    _previousLessonCtrl.dispose();
    _sulookScoreCtrl.dispose();
    _weeklyRemarksCtrl.dispose();
    for (final c in _batchClassControllers.values) {
      c.dispose();
    }
    _batchClassControllers.clear();
    super.dispose();
  }

  Map<String, String> _routineSelectionsFor(DailyReportSection section) {
    return _batchRoutineSelections.putIfAbsent(section, () => <String, String>{});
  }

  DailyClassScoreControllers _controllerForBatchStudent(String studentId) {
    return _batchClassControllers.putIfAbsent(
      studentId,
      DailyClassScoreControllers.new,
    );
  }

  void _clearBatchSelections() {
    _batchRoutineSelections.clear();
    for (final c in _batchClassControllers.values) {
      c.clear();
    }
  }

  List<StudentModel> _filteredStudents(AcademicProvider academic) {
    final active = academic.students
        .where((s) => s.status == 'active')
        .toList()
      ..sort(StudentModel.compareByRollNumber);
    if (_selectedBatchId == null || _selectedBatchId!.isEmpty) {
      return active;
    }
    return active.where((s) => s.batchId == _selectedBatchId).toList();
  }

  Map<String, StudentDailyReportModel> _dailyReportsByStudentForDate(
    List<StudentDailyReportModel> allDailyReports,
    String dateKey,
  ) {
    final map = <String, StudentDailyReportModel>{};
    for (final r in allDailyReports) {
      if (r.date == dateKey && r.studentId.isNotEmpty) {
        map.putIfAbsent(r.studentId, () => r);
      }
    }
    return map;
  }

  Set<String> _reportedIdsForCurrentMode({
    required List<StudentDailyReportModel> allDailyReports,
    required List<StudentWeeklySulookModel> allWeeklyReports,
  }) {
    if (_mode == _ReportSectionMode.daily) {
      final key = _formatDateKey(_selectedDate);
      return {
        for (final r in allDailyReports)
          if (r.date == key && r.isComplete) r.studentId,
      };
    }
    final weekKey = _formatDateKey(_selectedWeekEnd);
    return {
      for (final w in allWeeklyReports)
        if (w.weekEndDate == weekKey) w.studentId,
    };
  }

  StudentWeeklySulookModel? _findWeeklyReport(
    List<StudentWeeklySulookModel> allWeeklyReports,
    String studentId,
    String weekKey,
  ) {
    for (final w in allWeeklyReports) {
      if (w.studentId == studentId && w.weekEndDate == weekKey) return w;
    }
    return null;
  }

  bool _studentNeedsAnyEnabledSection(
    StudentModel student,
    Map<String, StudentDailyReportModel> dailyByStudent, {
    Set<DailyReportSection>? sections,
  }) {
    final existing = dailyByStudent[student.studentId];
    if (existing == null) return true;
    if (existing.isComplete) return false;
    final target = sections ?? _enabledSections;
    return target.any((sec) => !existing.hasSectionRecorded(sec));
  }

  StudentModel? _findFirstUnreportedStudent(
    List<StudentModel> students,
    Set<String> reportedIds,
  ) {
    for (final s in students) {
      if (!reportedIds.contains(s.studentId)) return s;
    }
    return null;
  }

  StudentModel? _findFirstDailyActionableStudent(
    List<StudentModel> selectableStudents,
    Map<String, StudentDailyReportModel> dailyByStudent,
  ) {
    for (final s in selectableStudents) {
      if (_studentNeedsAnyEnabledSection(s, dailyByStudent)) return s;
    }
    return selectableStudents.isNotEmpty ? selectableStudents.first : null;
  }

  StudentModel? _findNextDailyPendingStudent(
    List<StudentModel> selectableStudents,
    Map<String, StudentDailyReportModel> dailyByStudent, {
    required String afterStudentId,
  }) {
    if (selectableStudents.isEmpty) return null;
    final idx =
        selectableStudents.indexWhere((s) => s.studentId == afterStudentId);
    if (idx == -1) {
      return _findFirstDailyActionableStudent(
        selectableStudents,
        dailyByStudent,
      );
    }

    // Prefer a pending student who still has at least one enabled section unrecorded.
    for (var offset = 1; offset < selectableStudents.length; offset++) {
      final candidate =
          selectableStudents[(idx + offset) % selectableStudents.length];
      if (_studentNeedsAnyEnabledSection(candidate, dailyByStudent)) {
        return candidate;
      }
    }
    // Fall back to any other pending (partial/unreported) student.
    if (selectableStudents.length > 1) {
      return selectableStudents[(idx + 1) % selectableStudents.length];
    }
    return null;
  }

  StudentModel? _findNextUnreportedStudent(
    List<StudentModel> students,
    Set<String> reportedIds, {
    required String afterStudentId,
  }) {
    if (students.isEmpty) return null;
    final idx = students.indexWhere((s) => s.studentId == afterStudentId);
    if (idx == -1) {
      return _findFirstUnreportedStudent(students, reportedIds);
    }
    for (var offset = 1; offset < students.length; offset++) {
      final candidate = students[(idx + offset) % students.length];
      if (!reportedIds.contains(candidate.studentId)) return candidate;
    }
    return null;
  }

  StudentModel? _resolveSelectedStudent(
    List<StudentModel> students, {
    Set<String> reportedIds = const {},
    Map<String, StudentDailyReportModel>? dailyByStudent,
  }) {
    if (students.isEmpty) return null;
    if (_selectedStudentId != null) {
      for (final s in students) {
        if (s.studentId == _selectedStudentId) return s;
      }
    }
    if (_mode == _ReportSectionMode.daily && dailyByStudent != null) {
      return _findFirstDailyActionableStudent(students, dailyByStudent);
    }
    return _findFirstUnreportedStudent(students, reportedIds) ?? students.first;
  }

  void _resetDailyWizard({bool keepStudent = true}) {
    _autoAdvanceTimer?.cancel();
    _editingDailyId = null;
    _movingForward = false;
    _currentStep = 0;
    _jamathChoice = null;
    _haddadChoice = null;
    _qirathChoice = null;
    _activeCtrl.clear();
    _disciplineCtrl.clear();
    _previousLessonCtrl.clear();
    _editingDailyRemarks = '';
    if (!keepStudent) {
      _selectedStudentId = null;
    }
  }

  void _resetWeeklyForm({bool keepStudent = true}) {
    _editingWeeklyId = null;
    _sulookScoreCtrl.clear();
    _weeklyRemarksCtrl.clear();
    if (!keepStudent) {
      _selectedStudentId = null;
    }
  }

  void _loadDailyReportIntoWizard(StudentDailyReportModel report) {
    _autoAdvanceTimer?.cancel();
    final parsedDate = DateTime.tryParse(report.date);
    final recorded = report.recordedSections;
    setState(() {
      _mode = _ReportSectionMode.daily;
      if (parsedDate != null) _selectedDate = parsedDate;
      if (report.batchId.isNotEmpty) _selectedBatchId = report.batchId;
      _selectedStudentId = report.studentId;
      _editingDailyId = report.id;
      _editSections
        ..clear()
        ..addAll(recorded.isNotEmpty ? recorded : DailyReportSection.values);
      _movingForward = false;
      _currentStep = 0;
      _jamathChoice = report.jamath;
      _haddadChoice = report.haddadThasbeeh;
      _qirathChoice = report.qirath;
      _activeCtrl.text = report.classActive != null
          ? ReportParseUtils.formatScore(report.classActive!)
          : '';
      _disciplineCtrl.text = report.classDiscipline != null
          ? ReportParseUtils.formatScore(report.classDiscipline!)
          : '';
      _previousLessonCtrl.text = report.classPreviousLesson != null
          ? ReportParseUtils.formatScore(report.classPreviousLesson!)
          : '';
      _editingDailyRemarks = report.remarks;
    });
    _scrollToTop();
  }

  void _loadWeeklyReportIntoForm(StudentWeeklySulookModel report) {
    final parsedDate = DateTime.tryParse(report.weekEndDate);
    setState(() {
      _mode = _ReportSectionMode.weeklySulook;
      if (parsedDate != null) _selectedWeekEnd = _resolveWeekEnd(parsedDate);
      if (report.batchId.isNotEmpty) _selectedBatchId = report.batchId;
      _selectedStudentId = report.studentId;
      _editingWeeklyId = report.id;
      _sulookScoreCtrl.text = ReportParseUtils.formatScore(report.sulookScore);
      _weeklyRemarksCtrl.text = report.remarks;
    });
    _scrollToTop();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _stepStudent(
    List<StudentModel> students,
    int delta, {
    Set<String> reportedIds = const {},
    Map<String, StudentDailyReportModel>? dailyByStudent,
  }) {
    if (students.isEmpty) return;
    final current = _resolveSelectedStudent(
      students,
      reportedIds: reportedIds,
      dailyByStudent: dailyByStudent,
    );
    final idx = current != null
        ? students.indexWhere((s) => s.studentId == current.studentId)
        : 0;
    final nextIdx = (idx + delta).clamp(0, students.length - 1);
    if (nextIdx == idx) return;
    setState(() {
      _selectedStudentId = students[nextIdx].studentId;
      if (_mode == _ReportSectionMode.daily) {
        _resetDailyWizard();
      } else {
        _resetWeeklyForm();
      }
    });
  }

  Future<void> _pickDate() async {
    final initial = _mode == _ReportSectionMode.daily
        ? _selectedDate
        : _selectedWeekEnd;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _forestGreen,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (_mode == _ReportSectionMode.daily) {
        _selectedDate = picked;
        _resetDailyWizard(keepStudent: false);
        _clearBatchSelections();
      } else {
        _selectedWeekEnd = _resolveWeekEnd(picked);
        _resetWeeklyForm(keepStudent: false);
      }
    });
  }

  void _goToStep(int targetStep, {int? maxStep}) {
    _autoAdvanceTimer?.cancel();
    final ceiling = maxStep ?? 3;
    final clamped = targetStep.clamp(0, ceiling);
    if (clamped == _currentStep) return;
    setState(() {
      _movingForward = clamped > _currentStep;
      _currentStep = clamped;
    });
  }

  void _selectOptionAndAutoAdvance({
    required int stepIndex,
    required int totalSteps,
    required VoidCallback applySelection,
  }) {
    _autoAdvanceTimer?.cancel();
    setState(applySelection);
    if (stepIndex + 1 >= totalSteps) return;
    _autoAdvanceTimer = Timer(const Duration(milliseconds: 220), () {
      if (!mounted ||
          _mode != _ReportSectionMode.daily ||
          _currentStep != stepIndex) {
        return;
      }
      _goToStep(stepIndex + 1, maxStep: totalSteps - 1);
    });
  }

  void _toggleSectionPreference(DailyReportSection section) {
    final isEdit = _editingDailyId != null;
    final targetSet = isEdit ? _editSections : _enabledSections;
    if (targetSet.contains(section) && targetSet.length <= 1) {
      _showSnack(
        'At least 1 section must remain selected.',
        isError: true,
      );
      return;
    }
    _autoAdvanceTimer?.cancel();
    setState(() {
      if (targetSet.contains(section)) {
        targetSet.remove(section);
      } else {
        targetSet.add(section);
      }
      _currentStep = 0;
    });
  }

  Future<void> _saveDailyReport({
    required StudentModel student,
    required AuthProvider auth,
    required bool isAdmin,
    required List<DailyReportSection> editableSteps,
    required List<StudentModel> selectableStudents,
    required Map<String, StudentDailyReportModel> dailyByStudent,
    bool advanceToNextStudent = false,
  }) async {
    if (editableSteps.isEmpty) return;

    if (editableSteps.contains(DailyReportSection.classPerformance)) {
      if (!(_dailyStep4FormKey.currentState?.validate() ?? false)) return;
    }

    for (final sec in editableSteps) {
      if (sec == DailyReportSection.jamath && _jamathChoice == null) {
        _showSnack("Please select Jama'th status before saving.", isError: true);
        return;
      }
      if (sec == DailyReportSection.haddad && _haddadChoice == null) {
        _showSnack(
          'Please select Haddad & Thasbeeh status before saving.',
          isError: true,
        );
        return;
      }
      if (sec == DailyReportSection.qirath && _qirathChoice == null) {
        _showSnack("Please select Qira'th status before saving.", isError: true);
        return;
      }
    }

    setState(() => _isSavingDaily = true);
    try {
      final dateKey = _formatDateKey(_selectedDate);
      final user = auth.currentUser;
      final includeJamath = editableSteps.contains(DailyReportSection.jamath);
      final includeHaddad = editableSteps.contains(DailyReportSection.haddad);
      final includeQirath = editableSteps.contains(DailyReportSection.qirath);
      final includeClass =
          editableSteps.contains(DailyReportSection.classPerformance);

      final report = StudentDailyReportModel(
        id: StudentDailyReportModel.buildDocId(dateKey, student.studentId),
        studentId: student.studentId,
        studentName: student.name,
        rollNumber: student.rollNumber,
        batchId: student.batchId,
        batchName: student.batchName,
        date: dateKey,
        jamath: includeJamath ? _jamathChoice : null,
        haddadThasbeeh: includeHaddad ? _haddadChoice : null,
        qirath: includeQirath ? _qirathChoice : null,
        classActive: includeClass
            ? ReportParseUtils.parseScore(_activeCtrl.text)
            : null,
        classDiscipline: includeClass
            ? ReportParseUtils.parseScore(_disciplineCtrl.text)
            : null,
        classPreviousLesson: includeClass
            ? ReportParseUtils.parseScore(_previousLessonCtrl.text)
            : null,
        remarks: _editingDailyId != null ? _editingDailyRemarks : '',
        recordedByUid: user?.uid ?? '',
        recordedByName: user?.name.isNotEmpty == true
            ? user!.name
            : (isAdmin ? 'Administrator' : 'Teacher'),
        recordedByRole: isAdmin ? 'admin' : 'teacher',
      );

      final isEditing = _editingDailyId != null;
      final existingBeforeSave = dailyByStudent[student.studentId];
      await _reportService.saveDailyReport(
        report,
        previousDocId: _editingDailyId,
        allowUpdate: isEditing,
      );

      if (!mounted) return;
      final isMerge = !isEditing && existingBeforeSave != null;
      _showSnack(
        isEditing
            ? 'Daily report updated for ${student.name}.'
            : (isMerge
                ? 'Remaining sections merged for ${student.name}.'
                : 'Daily report saved for ${student.name}.'),
      );

      final updatedExisting = existingBeforeSave != null && !isEditing
          ? existingBeforeSave.mergeNewSections(report)
          : report;
      final updatedDailyMap = <String, StudentDailyReportModel>{
        ...dailyByStudent,
        student.studentId: updatedExisting,
      };
      final updatedSelectable = selectableStudents
          .where((s) => !(updatedDailyMap[s.studentId]?.isComplete ?? false))
          .toList();

      setState(() {
        if (advanceToNextStudent && updatedSelectable.isNotEmpty) {
          final nextCandidate = _findNextDailyPendingStudent(
            updatedSelectable,
            updatedDailyMap,
            afterStudentId: student.studentId,
          );
          _selectedStudentId = nextCandidate?.studentId ??
              _findFirstDailyActionableStudent(
                updatedSelectable,
                updatedDailyMap,
              )?.studentId;
        } else if (updatedExisting.isComplete) {
          _selectedStudentId = _findFirstDailyActionableStudent(
            updatedSelectable,
            updatedDailyMap,
          )?.studentId;
        } else {
          _selectedStudentId = student.studentId;
        }
        _resetDailyWizard(keepStudent: _selectedStudentId != null);
      });
    } on DuplicateReportException catch (e) {
      if (mounted) {
        _showSnack(e.message, isError: true);
        setState(() {
          _selectedStudentId = student.studentId;
          _resetDailyWizard();
        });
      }
    } catch (e) {
      if (mounted) {
        _showSnack('Could not save daily report: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSavingDaily = false);
    }
  }

  Future<void> _saveRoutineBatch({
    required List<StudentModel> pendingStudents,
    required AuthProvider auth,
    required bool isAdmin,
    required Map<String, StudentDailyReportModel> dailyByStudent,
  }) async {
    final section = _selectedBatchSection;
    if (section == DailyReportSection.classPerformance) return;
    final selections = _routineSelectionsFor(section);
    final dateKey = _formatDateKey(_selectedDate);
    final user = auth.currentUser;
    final recorderName = user?.name.isNotEmpty == true
        ? user!.name
        : (isAdmin ? 'Administrator' : 'Teacher');
    final recorderRole = isAdmin ? 'admin' : 'teacher';

    final reports = <StudentDailyReportModel>[];
    final targetIds = <String>[];

    for (final student in pendingStudents) {
      final alreadyRecorded =
          dailyByStudent[student.studentId]?.hasSectionRecorded(section) ??
              false;
      if (alreadyRecorded) continue;
      final choice = selections[student.studentId];
      if (choice == null || choice.isEmpty) continue;

      targetIds.add(student.studentId);
      reports.add(
        StudentDailyReportModel(
          id: StudentDailyReportModel.buildDocId(dateKey, student.studentId),
          studentId: student.studentId,
          studentName: student.name,
          rollNumber: student.rollNumber,
          batchId: student.batchId,
          batchName: student.batchName,
          date: dateKey,
          jamath: section == DailyReportSection.jamath ? choice : null,
          haddadThasbeeh: section == DailyReportSection.haddad ? choice : null,
          qirath: section == DailyReportSection.qirath ? choice : null,
          recordedByUid: user?.uid ?? '',
          recordedByName: recorderName,
          recordedByRole: recorderRole,
        ),
      );
    }

    if (reports.isEmpty) {
      _showSnack(
        'Select a status for at least 1 student before saving.',
        isError: true,
      );
      return;
    }

    setState(() => _isSavingBatch = true);
    try {
      final result = await _reportService.saveDailyReportsBatch(reports);
      if (!mounted) return;

      setState(() {
        for (final id in targetIds) {
          selections.remove(id);
        }
      });

      if (result.skippedDuplicates.isNotEmpty && result.savedCount == 0) {
        _showSnack(
          '${section.label} is already recorded for selected student(s).',
          isError: true,
        );
      } else if (result.skippedDuplicates.isNotEmpty) {
        _showSnack(
          'Saved ${section.label} for ${result.savedCount} student(s) (${result.skippedDuplicates.length} already recorded).',
        );
      } else {
        _showSnack(
          'Saved ${section.label} report for ${result.savedCount} student${result.savedCount == 1 ? '' : 's'}.',
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnack('Could not save ${section.label} report: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSavingBatch = false);
    }
  }

  Future<void> _saveClassPerformanceBatch({
    required List<StudentModel> pendingStudents,
    required AuthProvider auth,
    required bool isAdmin,
    required Map<String, StudentDailyReportModel> dailyByStudent,
  }) async {
    final dateKey = _formatDateKey(_selectedDate);
    final user = auth.currentUser;
    final recorderName = user?.name.isNotEmpty == true
        ? user!.name
        : (isAdmin ? 'Administrator' : 'Teacher');
    final recorderRole = isAdmin ? 'admin' : 'teacher';

    for (final student in pendingStudents) {
      final ctrl = _controllerForBatchStudent(student.studentId);
      if (ctrl.hasAnyInput && !ctrl.isCompleteAndValid) {
        _showSnack(
          'Enter all 3 valid scores (0 - 100) for ${student.name} or clear incomplete fields.',
          isError: true,
        );
        return;
      }
    }

    final reports = <StudentDailyReportModel>[];
    final targetIds = <String>[];

    for (final student in pendingStudents) {
      final alreadyRecorded = dailyByStudent[student.studentId]
              ?.hasSectionRecorded(DailyReportSection.classPerformance) ??
          false;
      if (alreadyRecorded) continue;
      final ctrl = _controllerForBatchStudent(student.studentId);
      if (!ctrl.isCompleteAndValid) continue;

      targetIds.add(student.studentId);
      reports.add(
        StudentDailyReportModel(
          id: StudentDailyReportModel.buildDocId(dateKey, student.studentId),
          studentId: student.studentId,
          studentName: student.name,
          rollNumber: student.rollNumber,
          batchId: student.batchId,
          batchName: student.batchName,
          date: dateKey,
          classActive: ctrl.activeScore,
          classDiscipline: ctrl.disciplineScore,
          classPreviousLesson: ctrl.previousLessonScore,
          recordedByUid: user?.uid ?? '',
          recordedByName: recorderName,
          recordedByRole: recorderRole,
        ),
      );
    }

    if (reports.isEmpty) {
      _showSnack(
        'Enter Active, Discipline & Previous Lesson marks for at least 1 student.',
        isError: true,
      );
      return;
    }

    setState(() => _isSavingBatch = true);
    try {
      final result = await _reportService.saveDailyReportsBatch(reports);
      if (!mounted) return;

      setState(() {
        for (final id in targetIds) {
          _batchClassControllers[id]?.clear();
        }
      });

      _showSnack(
        'Saved Class Performance report for ${result.savedCount} student${result.savedCount == 1 ? '' : 's'}.',
      );
    } catch (e) {
      if (mounted) {
        _showSnack('Could not save Class Performance report: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSavingBatch = false);
    }
  }

  Future<void> _saveWeeklySulook({
    required StudentModel student,
    required AuthProvider auth,
    required bool isAdmin,
    required List<StudentModel> visibleStudents,
    required Set<String> reportedIds,
    bool advanceToNextStudent = false,
  }) async {
    if (!(_weeklyFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isSavingWeekly = true);
    try {
      final weekKey = _formatDateKey(_selectedWeekEnd);
      final user = auth.currentUser;
      final report = StudentWeeklySulookModel(
        id: StudentWeeklySulookModel.buildDocId(weekKey, student.studentId),
        studentId: student.studentId,
        studentName: student.name,
        rollNumber: student.rollNumber,
        batchId: student.batchId,
        batchName: student.batchName,
        weekEndDate: weekKey,
        weekLabel: _formatWeekLabel(_selectedWeekEnd),
        sulookScore: ReportParseUtils.parseScore(_sulookScoreCtrl.text),
        remarks: _weeklyRemarksCtrl.text.trim(),
        recordedByUid: user?.uid ?? '',
        recordedByName:
            user?.name.isNotEmpty == true ? user!.name : (isAdmin ? 'Administrator' : 'Teacher'),
        recordedByRole: isAdmin ? 'admin' : 'teacher',
      );

      final isEditing = _editingWeeklyId != null;
      await _reportService.saveWeeklySulook(
        report,
        previousDocId: _editingWeeklyId,
        allowUpdate: isEditing,
      );

      if (!mounted) return;
      _showSnack(
        isEditing
            ? 'Weekly Sulook updated for ${student.name}.'
            : 'Weekly Sulook saved for ${student.name}.',
      );

      final updatedReported = {...reportedIds, student.studentId};
      setState(() {
        if (advanceToNextStudent && visibleStudents.isNotEmpty) {
          final nextUnreported = _findNextUnreportedStudent(
            visibleStudents,
            updatedReported,
            afterStudentId: student.studentId,
          );
          _selectedStudentId = nextUnreported?.studentId ?? student.studentId;
        } else {
          _selectedStudentId = student.studentId;
        }
        _resetWeeklyForm();
      });
    } on DuplicateReportException catch (e) {
      if (mounted) {
        _showSnack(e.message, isError: true);
        setState(() {
          _selectedStudentId = student.studentId;
          _resetWeeklyForm();
        });
      }
    } catch (e) {
      if (mounted) {
        _showSnack('Could not save weekly Sulook: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSavingWeekly = false);
    }
  }

  Future<void> _confirmDeleteDaily(StudentDailyReportModel report) async {
    final confirmed = await _showDeleteDialog(
      title: 'Delete Daily Report?',
      message:
          'Remove daily report for ${report.studentName} on ${report.date}? This cannot be undone.',
    );
    if (confirmed != true) return;
    await _reportService.deleteDailyReport(report.id);
    if (!mounted) return;
    if (_editingDailyId == report.id) {
      setState(_resetDailyWizard);
    }
    _showSnack('Deleted daily report for ${report.studentName}.');
  }

  Future<void> _confirmDeleteWeekly(StudentWeeklySulookModel report) async {
    final confirmed = await _showDeleteDialog(
      title: 'Delete Weekly Sulook?',
      message:
          'Remove weekly Sulook evaluation for ${report.studentName} (${report.weekLabel.isNotEmpty ? report.weekLabel : report.weekEndDate})?',
    );
    if (confirmed != true) return;
    await _reportService.deleteWeeklySulook(report.id);
    if (!mounted) return;
    if (_editingWeeklyId == report.id) {
      setState(_resetWeeklyForm);
    }
    _showSnack('Deleted weekly Sulook for ${report.studentName}.');
  }

  Future<bool?> _showDeleteDialog({
    required String title,
    required String message,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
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
    final students = _filteredStudents(academic);

    final body = Container(
      color: _ivoryBg,
      child: StreamBuilder<List<StudentDailyReportModel>>(
        stream: _dailyReportsStream,
        builder: (context, dailySnap) {
          return StreamBuilder<List<StudentWeeklySulookModel>>(
            stream: _weeklySulookStream,
            builder: (context, weeklySnap) {
              final allDailyReports = dailySnap.data ?? const [];
              final allWeeklyReports = weeklySnap.data ?? const [];
              final dateKey = _formatDateKey(_selectedDate);
              final dailyByStudent = _dailyReportsByStudentForDate(
                allDailyReports,
                dateKey,
              );
              final reportedIds = _reportedIdsForCurrentMode(
                allDailyReports: allDailyReports,
                allWeeklyReports: allWeeklyReports,
              );

              final List<StudentModel> selectableStudents;
              final int pendingCount;
              if (_mode == _ReportSectionMode.daily) {
                final pendingList = students
                    .where(
                      (s) => !(dailyByStudent[s.studentId]?.isComplete ?? false),
                    )
                    .toList();
                pendingCount = pendingList.length;
                selectableStudents = _editingDailyId != null
                    ? students
                        .where(
                          (s) =>
                              !(dailyByStudent[s.studentId]?.isComplete ??
                                  false) ||
                              s.studentId == _selectedStudentId,
                        )
                        .toList()
                    : pendingList;
              } else {
                selectableStudents = students;
                pendingCount = students
                    .where((s) => !reportedIds.contains(s.studentId))
                    .length;
              }

              final selectedStudent = _resolveSelectedStudent(
                selectableStudents,
                reportedIds: reportedIds,
                dailyByStudent: dailyByStudent,
              );
              final selectedExistingDaily = selectedStudent != null
                  ? dailyByStudent[selectedStudent.studentId]
                  : null;
              final isBatchDailyEntry =
                  _mode == _ReportSectionMode.daily && _editingDailyId == null;

              final bodyContent = LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final isMobile = width < 640;
                  final hPad = width < 380 ? 12.0 : (isMobile ? 16.0 : 24.0);

                  return SingleChildScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      hPad,
                      16,
                      hPad,
                      isMobile ? 104 : 36,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 920),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildTopBanner(isAdmin, isMobile),
                            const SizedBox(height: 16),
                            _buildModeSwitcher(),
                            const SizedBox(height: 14),
                            _buildContextSelectorCard(
                              batches: batches,
                              allBatchStudents: students,
                              selectableStudents: selectableStudents,
                              selectedStudent: selectedStudent,
                              reportedIds: reportedIds,
                              pendingCount: pendingCount,
                              dailyByStudent: dailyByStudent,
                              isMobile: isMobile,
                            ),
                            if (isBatchDailyEntry) ...[
                              const SizedBox(height: 12),
                              DailySectionSelectorCard(
                                activeSection: _selectedBatchSection,
                                students: students,
                                dailyByStudent: dailyByStudent,
                                onSelectSection: (section) => setState(
                                  () => _selectedBatchSection = section,
                                ),
                                isMobile: isMobile,
                              ),
                            ] else if (_mode == _ReportSectionMode.daily) ...[
                              const SizedBox(height: 12),
                              _buildSectionToggleCard(
                                existingDaily: selectedExistingDaily,
                                isEditing: _editingDailyId != null,
                                isMobile: isMobile,
                              ),
                            ],
                            const SizedBox(height: 16),
                            if (students.isEmpty)
                              _buildNoStudentsCard()
                            else if (isBatchDailyEntry)
                              DailyReportBatchEntryCard(
                                activeSection: _selectedBatchSection,
                                selectedDate: _selectedDate,
                                batchLabel: _resolveSelectedBatchLabel(batches),
                                students: students,
                                dailyByStudent: dailyByStudent,
                                routineSelections: _routineSelectionsFor(
                                  _selectedBatchSection,
                                ),
                                controllerForStudent:
                                    _controllerForBatchStudent,
                                isSaving: _isSavingBatch,
                                isMobile: isMobile,
                                onSelectRoutine: (studentId, status) {
                                  setState(() {
                                    final map = _routineSelectionsFor(
                                      _selectedBatchSection,
                                    );
                                    if (map[studentId] == status) {
                                      map.remove(studentId);
                                    } else {
                                      map[studentId] = status;
                                    }
                                  });
                                },
                                onMarkAllDone: (pendingList) {
                                  setState(() {
                                    final map = _routineSelectionsFor(
                                      _selectedBatchSection,
                                    );
                                    for (final s in pendingList) {
                                      map[s.studentId] = 'Done';
                                    }
                                  });
                                },
                                onClearSelections: () {
                                  setState(() {
                                    _routineSelectionsFor(
                                      _selectedBatchSection,
                                    ).clear();
                                  });
                                },
                                onSaveRoutineBatch: (pendingList) =>
                                    _saveRoutineBatch(
                                  pendingStudents: pendingList,
                                  auth: auth,
                                  isAdmin: isAdmin,
                                  dailyByStudent: dailyByStudent,
                                ),
                                onSaveClassBatch: (pendingList) =>
                                    _saveClassPerformanceBatch(
                                  pendingStudents: pendingList,
                                  auth: auth,
                                  isAdmin: isAdmin,
                                  dailyByStudent: dailyByStudent,
                                ),
                                onSwitchSection: (section) => setState(
                                  () => _selectedBatchSection = section,
                                ),
                                onScoreChanged: () => setState(() {}),
                              )
                            else if (selectedStudent == null)
                              _buildNoStudentsCard()
                            else if (_mode == _ReportSectionMode.daily)
                              _buildDailyWizardCard(
                                student: selectedStudent,
                                selectableStudents: selectableStudents,
                                dailyByStudent: dailyByStudent,
                                auth: auth,
                                isAdmin: isAdmin,
                                isMobile: isMobile,
                              )
                            else
                              _buildWeeklySulookCard(
                                student: selectedStudent,
                                students: students,
                                reportedIds: reportedIds,
                                auth: auth,
                                isAdmin: isAdmin,
                                isMobile: isMobile,
                                allWeeklyReports: allWeeklyReports,
                              ),
                            const SizedBox(height: 24),
                            _buildSubmittedReportsSection(
                              batches: batches,
                              allDailyReports: allDailyReports,
                              allWeeklyReports: allWeeklyReports,
                              isLoading:
                                  dailySnap.connectionState ==
                                      ConnectionState.waiting ||
                                  weeklySnap.connectionState ==
                                      ConnectionState.waiting,
                              isMobile: isMobile,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );

              return bodyContent;
            },
          );
        },
      ),
    );

    if (isAdmin) {
      return AdminShellScreen(
        title: 'Daily Report',
        activeRoute: AppRoutes.adminDailyReport,
        child: body,
      );
    }

    return TeacherShellScreen(
      title: 'Daily Report',
      activeRoute: AppRoutes.teacherDailyReport,
      showBackButton: Navigator.canPop(context),
      child: body,
    );
  }

  Widget _buildTopBanner(bool isAdmin, bool isMobile) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF17381D), _forestGreen, Color(0xFF112F1C)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _forestGreen.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: isMobile ? 44 : 50,
            height: isMobile ? 44 : 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22),
              ),
            ),
            child: const Icon(
              Icons.assignment_turned_in_rounded,
              color: Color(0xFFA7F3D0),
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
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
                      'Student Activity & Sulook',
                      style: GoogleFonts.outfit(
                        fontSize: isMobile ? 17 : 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFD4AF37).withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        isAdmin ? 'ADMIN AUDIT' : 'DAILY REPORT',
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFFDE68A),
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  "Track daily Jama'th, Haddad & Thasbeeh, Qira'th, Class marks & weekly Sulook scores.",
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFFD1FAE5),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSwitcher() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildModeSegment(
            mode: _ReportSectionMode.daily,
            label: 'Daily Report',
            icon: Icons.check_circle_outline_rounded,
          ),
          const SizedBox(width: 6),
          _buildModeSegment(
            mode: _ReportSectionMode.weeklySulook,
            label: 'Weekly Sulook',
            icon: Icons.workspace_premium_outlined,
          ),
        ],
      ),
    );
  }

  Widget _buildModeSegment({
    required _ReportSectionMode mode,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _mode == mode;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            _autoAdvanceTimer?.cancel();
            if (_mode == mode) return;
            setState(() {
              _mode = mode;
              if (_editingDailyId == null && _editingWeeklyId == null) {
                _selectedStudentId = null;
              }
            });
          },
          borderRadius: BorderRadius.circular(13),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
            decoration: BoxDecoration(
              color: isSelected ? _forestGreen : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: isSelected ? Colors.white : AppTheme.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContextSelectorCard({
    required List<BatchModel> batches,
    required List<StudentModel> allBatchStudents,
    required List<StudentModel> selectableStudents,
    required StudentModel? selectedStudent,
    required Set<String> reportedIds,
    required int pendingCount,
    required Map<String, StudentDailyReportModel> dailyByStudent,
    required bool isMobile,
  }) {
    final dateTitle = _mode == _ReportSectionMode.daily
        ? DateFormat('EEE, dd MMM yyyy').format(_selectedDate)
        : 'Ending ${DateFormat('dd MMM yyyy').format(_selectedWeekEnd)}';
    final weekSub = _mode == _ReportSectionMode.weeklySulook
        ? _formatWeekLabel(_selectedWeekEnd)
        : null;

    final allWeeklyReported = _mode == _ReportSectionMode.weeklySulook &&
        allBatchStudents.isNotEmpty &&
        pendingCount == 0;
    final allReportedPeriodLabel = _mode == _ReportSectionMode.daily
        ? DateFormat('dd MMM yyyy').format(_selectedDate)
        : _formatWeekLabel(_selectedWeekEnd);

    final validBatchValue = batches.any((b) => b.batchId == _selectedBatchId)
        ? _selectedBatchId
        : null;
    final currentIdx = selectedStudent != null
        ? selectableStudents
            .indexWhere((s) => s.studentId == selectedStudent.studentId)
        : -1;

    final String studentFieldLabel;
    if (allBatchStudents.isEmpty) {
      studentFieldLabel = 'Student (None in Batch)';
    } else if (_mode == _ReportSectionMode.daily &&
        selectableStudents.isEmpty) {
      studentFieldLabel =
          'Student (0 pending • All ${allBatchStudents.length} completed)';
    } else {
      final pos = currentIdx >= 0 ? currentIdx + 1 : 0;
      studentFieldLabel =
          'Student ($pos of ${selectableStudents.length} • $pendingCount pending)';
    }

    final dateButton = InkWell(
      onTap: _pickDate,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _emeraldMint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.calendar_today_rounded,
                size: 16,
                color: _forestGreen,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _mode == _ReportSectionMode.daily ? 'DATE' : 'WEEK',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Text(
                    dateTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (weekSub != null)
                    Text(
                      weekSub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const Icon(
              Icons.edit_calendar_rounded,
              size: 18,
              color: _forestGreen,
            ),
          ],
        ),
      ),
    );

    final batchDropdown = DropdownButtonFormField<String?>(
      key: ValueKey<String?>('batch_$validBatchValue'),
      initialValue: validBatchValue,
      isExpanded: true,
      dropdownColor: Colors.white,
      decoration: InputDecoration(
        labelText: 'Batch',
        prefixIcon: const Icon(
          Icons.auto_awesome_motion_rounded,
          color: _forestGreen,
          size: 19,
        ),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
      onChanged: (val) {
        setState(() {
          _selectedBatchId = val;
          _selectedStudentId = null;
          _resetDailyWizard(keepStudent: false);
          _resetWeeklyForm(keepStudent: false);
          _clearBatchSelections();
        });
      },
    );

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isMobile) ...[
            dateButton,
            const SizedBox(height: 12),
            batchDropdown,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: dateButton),
                const SizedBox(width: 12),
                Expanded(child: batchDropdown),
              ],
            ),
          if (_mode == _ReportSectionMode.weeklySulook ||
              _editingDailyId != null) ...[
            const SizedBox(height: 12),

            // Student Selector + Prev/Next Switcher
            Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey<String?>(
                    'student_${selectedStudent?.studentId}_${selectableStudents.length}_${_mode.name}',
                  ),
                  initialValue: selectedStudent?.studentId,
                  isExpanded: true,
                  dropdownColor: Colors.white,
                  hint: Text(
                    allBatchStudents.isNotEmpty && selectableStudents.isEmpty
                        ? 'All students completed'
                        : 'Select pending student',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  decoration: InputDecoration(
                    labelText: studentFieldLabel,
                    prefixIcon: const Icon(
                      Icons.person_rounded,
                      color: _forestGreen,
                      size: 20,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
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
                  items: selectableStudents.map((s) {
                    final prefix =
                        s.rollNumber.isNotEmpty ? '#${s.rollNumber} • ' : '';
                    final batchSuffix =
                        s.batchName.isNotEmpty ? ' (${s.batchName})' : '';
                    final existingDaily = _mode == _ReportSectionMode.daily
                        ? dailyByStudent[s.studentId]
                        : null;
                    final isDailyPartial =
                        existingDaily != null && existingDaily.isPartial;
                    final isReportedInMode = _mode == _ReportSectionMode.daily
                        ? (existingDaily?.isComplete ?? false)
                        : reportedIds.contains(s.studentId);

                    return DropdownMenuItem<String>(
                      value: s.studentId,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$prefix${s.name}$batchSuffix',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isDailyPartial) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFFDE68A),
                                ),
                              ),
                              child: Text(
                                'Partial • ${existingDaily.pendingSectionCount} pending',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ] else if (isReportedInMode) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: _forestGreen,
                            ),
                          ],
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: selectableStudents.isEmpty
                      ? null
                      : (val) {
                          if (val == null) return;
                          setState(() {
                            _selectedStudentId = val;
                            _resetDailyWizard();
                            _resetWeeklyForm();
                          });
                        },
                ),
              ),
              const SizedBox(width: 8),
              _buildNavSquareButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Previous Student',
                enabled: currentIdx > 0,
                onTap: () => _stepStudent(
                  selectableStudents,
                  -1,
                  reportedIds: reportedIds,
                  dailyByStudent: dailyByStudent,
                ),
              ),
              const SizedBox(width: 6),
              _buildNavSquareButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Next Student',
                enabled: currentIdx >= 0 &&
                    currentIdx + 1 < selectableStudents.length,
                onTap: () => _stepStudent(
                  selectableStudents,
                  1,
                  reportedIds: reportedIds,
                  dailyByStudent: dailyByStudent,
                ),
              ),
            ],
          ),
          ],

          if (allWeeklyReported) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: _emeraldMint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _forestGreen.withValues(alpha: 0.24)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.task_alt_rounded,
                    size: 18,
                    color: _forestGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'All students in this batch are reported for $allReportedPeriodLabel (${allBatchStudents.length}/${allBatchStudents.length}).',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _forestGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionToggleCard({
    required StudentDailyReportModel? existingDaily,
    required bool isEditing,
    required bool isMobile,
  }) {
    final activeSet = isEditing ? _editSections : _enabledSections;
    final lockedCount = !isEditing && existingDaily != null
        ? existingDaily.completedSectionCount
        : 0;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 18,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _emeraldMint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      size: 15,
                      color: _forestGreen,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isEditing ? 'Sections in Report' : 'Sections to Enter',
                    style: GoogleFonts.outfit(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (lockedCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            size: 11,
                            color: Color(0xFF92400E),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$lockedCount locked',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _emeraldMint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${activeSet.length} / 4 active',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _forestGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isEditing
                ? 'Update recorded sections or enable additional sections below.'
                : 'Toggle which sections to record across students. Already-recorded sections stay locked.',
            style: GoogleFonts.inter(
              fontSize: 11.5,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: DailyReportSection.values.map((section) {
              final isSelected = activeSet.contains(section);
              final isLockedRecorded = !isEditing &&
                  (existingDaily?.hasSectionRecorded(section) ?? false);

              final Color bg;
              final Color borderCol;
              final Color labelColor;
              if (isSelected && !isLockedRecorded) {
                bg = _emeraldMint;
                borderCol = _forestGreen;
                labelColor = _forestGreen;
              } else if (isLockedRecorded) {
                bg = isSelected
                    ? const Color(0xFFF0FDF4)
                    : const Color(0xFFF8FAFC);
                borderCol = _forestGreen.withValues(alpha: 0.32);
                labelColor = _forestGreen;
              } else {
                bg = const Color(0xFFF8FAFC);
                borderCol = AppTheme.borderLight;
                labelColor = AppTheme.textSecondary;
              }

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _toggleSectionPreference(section),
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: borderCol,
                        width: isSelected ? 1.4 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 16,
                          color: isSelected
                              ? _forestGreen
                              : AppTheme.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          section.label,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: labelColor,
                          ),
                        ),
                        if (isLockedRecorded) ...[
                          const SizedBox(width: 5),
                          Tooltip(
                            message: 'Already recorded for selected student',
                            child: Icon(
                              Icons.lock_outline_rounded,
                              size: 13,
                              color: _forestGreen.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildNavSquareButton({
    required IconData icon,
    required String tooltip,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? _emeraldMint : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 42,
            height: 46,
            child: Icon(
              icon,
              size: 22,
              color: enabled ? _forestGreen : AppTheme.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAlreadyReportedCard({
    required StudentModel student,
    required bool isMobile,
    required String subtitle,
    List<Widget> pills = const [],
    List<Widget> scoreChips = const [],
    String? highlightScoreLabel,
    String remarks = '',
    StudentModel? nextUnreported,
  }) {
    final nextPrefix = nextUnreported != null &&
            nextUnreported.rollNumber.isNotEmpty
        ? '#${nextUnreported.rollNumber} '
        : '';

    return Container(
      padding: EdgeInsets.all(isMobile ? 18 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _forestGreen.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: _forestGreen.withValues(alpha: 0.06),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _emeraldMint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.verified_rounded,
                  color: _forestGreen,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Already Reported',
                          style: GoogleFonts.outfit(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _emeraldMint,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 12,
                                color: _forestGreen,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Locked',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _forestGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        height: 1.4,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (pills.isNotEmpty ||
              scoreChips.isNotEmpty ||
              highlightScoreLabel != null ||
              remarks.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (highlightScoreLabel != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _emeraldMint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        highlightScoreLabel,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: _forestGreen,
                        ),
                      ),
                    ),
                  if (pills.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: pills,
                    ),
                  if (pills.isNotEmpty && scoreChips.isNotEmpty)
                    const SizedBox(height: 10),
                  if (scoreChips.isNotEmpty)
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: scoreChips,
                    ),
                  if (remarks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Remarks: $remarks',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (nextUnreported != null)
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _selectedStudentId = nextUnreported.studentId;
                  _resetDailyWizard();
                  _resetWeeklyForm();
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _forestGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      'Next Unreported Student ($nextPrefix${nextUnreported.name})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 18),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: _emeraldMint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.done_all_rounded,
                    size: 18,
                    color: _forestGreen,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'All ${student.batchName.isNotEmpty ? student.batchName : 'batch'} students are reported for this period.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _forestGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: AppTheme.textMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Edit via Submitted List: use the pencil icon (or delete first) in the submitted reports section below.',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNoStudentsCard() {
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
              Icons.groups_outlined,
              size: 32,
              color: _forestGreen,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No Active Students Found',
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Select another batch or add active students to record Daily Reports.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== SECTION-LOCKED ANIMATED WIZARD CARD ====================
  Widget _buildDailyWizardCard({
    required StudentModel student,
    required List<StudentModel> selectableStudents,
    required Map<String, StudentDailyReportModel> dailyByStudent,
    required AuthProvider auth,
    required bool isAdmin,
    required bool isMobile,
  }) {
    final existingDaily = dailyByStudent[student.studentId];
    final nextPending = _findNextDailyPendingStudent(
      selectableStudents,
      dailyByStudent,
      afterStudentId: student.studentId,
    );

    if (existingDaily != null &&
        existingDaily.isComplete &&
        _editingDailyId == null) {
      return _buildAlreadyReportedCard(
        student: student,
        isMobile: isMobile,
        subtitle:
            'Daily report already submitted for ${student.name} on ${DateFormat('EEE, dd MMM yyyy').format(_selectedDate)}.',
        pills: [
          _buildStatusPill("Jama'th", existingDaily.jamath),
          _buildStatusPill('Haddad & Thasbeeh', existingDaily.haddadThasbeeh),
          _buildStatusPill("Qira'th", existingDaily.qirath),
        ],
        scoreChips: [
          if (existingDaily.hasAnyClassMarks) ...[
            _buildClassMarkChip('Active', existingDaily.classActive),
            _buildClassMarkChip('Discipline', existingDaily.classDiscipline),
            _buildClassMarkChip(
              'Prev Lesson',
              existingDaily.classPreviousLesson,
            ),
            if (existingDaily.classAverage != null)
              _buildClassMarkChip('Avg', existingDaily.classAverage),
          ] else
            Text(
              'Class Performance: Not Recorded',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
        ],
        remarks: existingDaily.remarks,
        nextUnreported: nextPending,
      );
    }

    final isEditing = _editingDailyId != null;
    final activeToggleSet = isEditing ? _editSections : _enabledSections;
    final lockedSections = isEditing
        ? const <DailyReportSection>{}
        : {
            for (final s in DailyReportSection.values)
              if (existingDaily?.hasSectionRecorded(s) ?? false) s,
          };
    final selectedOrdered = [
      for (final s in DailyReportSection.values)
        if (activeToggleSet.contains(s)) s,
    ];
    final editableSteps = [
      for (final s in selectedOrdered)
        if (!lockedSections.contains(s)) s,
    ];

    // Selected toggle sections are all already recorded for this partial student
    if (editableSteps.isEmpty && existingDaily != null && !isEditing) {
      return _buildSelectedSectionsLockedCard(
        student: student,
        existingDaily: existingDaily,
        selectedOrdered: selectedOrdered,
        nextPending: nextPending,
        isMobile: isMobile,
      );
    }

    final stepIndex = _currentStep.clamp(0, editableSteps.length - 1);
    final totalSteps = editableSteps.length;
    final activeSection = editableSteps[stepIndex];
    final stepNumberStr =
        '${(stepIndex + 1).toString().padLeft(2, '0')} of ${totalSteps.toString().padLeft(2, '0')}';
    final progress = (stepIndex + 1) / totalSteps;
    final hasNextStudent = !isEditing && nextPending != null;

    return Container(
      padding: EdgeInsets.all(isMobile ? 18 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D4314).withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isEditing) ...[
            _buildEditingBanner(
              label:
                  'Editing Report: ${student.name} • ${_formatDateKey(_selectedDate)}',
              onCancel: () => setState(_resetDailyWizard),
            ),
            const SizedBox(height: 14),
          ],

          if (!isEditing && lockedSections.isNotEmpty) ...[
            _buildLockedSectionsBanner(
              existingDaily: existingDaily!,
              lockedSections: lockedSections,
            ),
            const SizedBox(height: 14),
          ],

          // Step Header Row (< back arrow + student label + "01 of NN")
          Row(
            children: [
              InkWell(
                onTap: stepIndex > 0
                    ? () => _goToStep(stepIndex - 1, maxStep: totalSteps - 1)
                    : null,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: stepIndex > 0
                        ? _emeraldMint
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: 22,
                    color: stepIndex > 0 ? _forestGreen : AppTheme.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      student.batchName.isNotEmpty
                          ? '${student.batchName}${student.rollNumber.isNotEmpty ? ' • #${student.rollNumber}' : ''}'
                          : 'Daily Activity Assessment',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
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
                  stepNumberStr,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: _forestGreen,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Smooth Top Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 1.0 / totalSteps, end: progress),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 7,
                  backgroundColor: const Color(0xFFE8EEF2),
                  valueColor: const AlwaysStoppedAnimation<Color>(_forestGreen),
                );
              },
            ),
          ),
          const SizedBox(height: 18),

          // Animated Step Body (Horizontal Slide + Fade)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final expectedKey =
                  ValueKey<String>('${activeSection.name}_$stepIndex');
              final isIncoming = child.key == expectedKey;
              final beginOffset = isIncoming
                  ? Offset(_movingForward ? 0.14 : -0.14, 0)
                  : Offset(_movingForward ? -0.14 : 0.14, 0);
              return SlideTransition(
                position: Tween<Offset>(
                  begin: beginOffset,
                  end: Offset.zero,
                ).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              );
            },
            child: KeyedSubtree(
              key: ValueKey<String>('${activeSection.name}_$stepIndex'),
              child: _buildCurrentWizardStep(
                student: student,
                selectableStudents: selectableStudents,
                dailyByStudent: dailyByStudent,
                editableSteps: editableSteps,
                stepIndex: stepIndex,
                activeSection: activeSection,
                isPartialMerge: !isEditing && lockedSections.isNotEmpty,
                auth: auth,
                isAdmin: isAdmin,
                hasNextStudent: hasNextStudent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLockedSectionsBanner({
    required StudentDailyReportModel existingDaily,
    required Set<DailyReportSection> lockedSections,
  }) {
    String labelForLocked(DailyReportSection sec) {
      switch (sec) {
        case DailyReportSection.jamath:
          return "Jama'th: ${existingDaily.jamath}";
        case DailyReportSection.haddad:
          return 'Haddad: ${existingDaily.haddadThasbeeh}';
        case DailyReportSection.qirath:
          return "Qira'th: ${existingDaily.qirath}";
        case DailyReportSection.classPerformance:
          final avg = existingDaily.classAverage;
          return avg != null
              ? 'Class: Avg ${avg.toStringAsFixed(1)}/100'
              : 'Class Performance';
      }
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _forestGreen.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: _forestGreen,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Already Recorded for ${DateFormat('dd MMM yyyy').format(_selectedDate)} (${lockedSections.length}/4 Locked)',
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
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final sec in DailyReportSection.values)
                if (lockedSections.contains(sec))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _forestGreen.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 13,
                          color: _forestGreen,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          labelForLocked(sec),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _forestGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'New entry skips locked sections and merges remaining fields cleanly. Edit locked items via Submitted Daily Reports below.',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedSectionsLockedCard({
    required StudentModel student,
    required StudentDailyReportModel existingDaily,
    required List<DailyReportSection> selectedOrdered,
    required StudentModel? nextPending,
    required bool isMobile,
  }) {
    final sectionSummary = selectedOrdered.length == 1
        ? '${selectedOrdered.first.label} is already recorded for ${student.name}. Select another section or tap Next Pending Student ->'
        : '${selectedOrdered.map((s) => s.label).join(', ')} are already recorded for ${student.name}. Select another section or tap Next Pending Student ->';

    final pendingList = existingDaily.pendingSections;
    final nextPrefix = nextPending != null && nextPending.rollNumber.isNotEmpty
        ? '#${nextPending.rollNumber} '
        : '';

    return Container(
      padding: EdgeInsets.all(isMobile ? 18 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _forestGreen.withValues(alpha: 0.28)),
        boxShadow: [
          BoxShadow(
            color: _forestGreen.withValues(alpha: 0.06),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _emeraldMint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.lock_clock_rounded,
                  color: _forestGreen,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          student.name,
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _emeraldMint,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 12,
                                color: _forestGreen,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Already Recorded',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _forestGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      sectionSummary,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        height: 1.45,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildStatusPill("Jama'th", existingDaily.jamath),
                    _buildStatusPill(
                      'Haddad & Thasbeeh',
                      existingDaily.haddadThasbeeh,
                    ),
                    _buildStatusPill("Qira'th", existingDaily.qirath),
                  ],
                ),
                const SizedBox(height: 8),
                if (existingDaily.hasAnyClassMarks)
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _buildClassMarkChip('Active', existingDaily.classActive),
                      _buildClassMarkChip(
                        'Discipline',
                        existingDaily.classDiscipline,
                      ),
                      _buildClassMarkChip(
                        'Prev Lesson',
                        existingDaily.classPreviousLesson,
                      ),
                    ],
                  )
                else
                  Text(
                    'Class Performance: Not Recorded',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (pendingList.isNotEmpty) ...[
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _enabledSections
                    ..clear()
                    ..addAll(pendingList);
                  _currentStep = 0;
                });
              },
              icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
              label: Text(
                'Enter Pending (${pendingList.map((s) => s.label).join(', ')})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _forestGreen,
                side: BorderSide(color: _forestGreen.withValues(alpha: 0.4)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (nextPending != null)
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _selectedStudentId = nextPending.studentId;
                  _resetDailyWizard();
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _forestGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      'Next Pending Student ($nextPrefix${nextPending.name})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 18),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: AppTheme.textMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'To change an already-recorded section, use the Edit pencil icon in Submitted Daily Reports below.',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEditingBanner({
    required String label,
    required VoidCallback onCancel,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          const Icon(Icons.edit_note_rounded, size: 18, color: Color(0xFF92400E)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF92400E),
              ),
            ),
          ),
          TextButton(
            onPressed: onCancel,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF92400E),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Cancel Edit'),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentWizardStep({
    required StudentModel student,
    required List<StudentModel> selectableStudents,
    required Map<String, StudentDailyReportModel> dailyByStudent,
    required List<DailyReportSection> editableSteps,
    required int stepIndex,
    required DailyReportSection activeSection,
    required bool isPartialMerge,
    required AuthProvider auth,
    required bool isAdmin,
    required bool hasNextStudent,
  }) {
    final totalSteps = editableSteps.length;
    final isFinalStep = stepIndex == totalSteps - 1;
    final onPrevious = stepIndex > 0
        ? () => _goToStep(stepIndex - 1, maxStep: totalSteps - 1)
        : null;

    switch (activeSection) {
      case DailyReportSection.jamath:
        return _buildActivityStep(
          title: "Jama'th",
          subtitle: "Tap an option to select today's Jama'ath status",
          selectedValue: _jamathChoice,
          onSelect: (val) => _selectOptionAndAutoAdvance(
            stepIndex: stepIndex,
            totalSteps: totalSteps,
            applySelection: () => _jamathChoice = val,
          ),
          onPrevious: onPrevious,
          isFinalStep: isFinalStep,
          editableSteps: editableSteps,
          currentStepIndex: stepIndex,
          student: student,
          selectableStudents: selectableStudents,
          dailyByStudent: dailyByStudent,
          isPartialMerge: isPartialMerge,
          auth: auth,
          isAdmin: isAdmin,
          hasNextStudent: hasNextStudent,
        );
      case DailyReportSection.haddad:
        return _buildActivityStep(
          title: 'Haddad & Thasbeeh',
          subtitle:
              'Tap an option to select Haddad Rathib & Thasbeeh completion',
          selectedValue: _haddadChoice,
          onSelect: (val) => _selectOptionAndAutoAdvance(
            stepIndex: stepIndex,
            totalSteps: totalSteps,
            applySelection: () => _haddadChoice = val,
          ),
          onPrevious: onPrevious,
          isFinalStep: isFinalStep,
          editableSteps: editableSteps,
          currentStepIndex: stepIndex,
          student: student,
          selectableStudents: selectableStudents,
          dailyByStudent: dailyByStudent,
          isPartialMerge: isPartialMerge,
          auth: auth,
          isAdmin: isAdmin,
          hasNextStudent: hasNextStudent,
        );
      case DailyReportSection.qirath:
        return _buildActivityStep(
          title: "Qira'th",
          subtitle: "Tap an option to select today's Quran recitation status",
          selectedValue: _qirathChoice,
          onSelect: (val) => _selectOptionAndAutoAdvance(
            stepIndex: stepIndex,
            totalSteps: totalSteps,
            applySelection: () => _qirathChoice = val,
          ),
          onPrevious: onPrevious,
          isFinalStep: isFinalStep,
          editableSteps: editableSteps,
          currentStepIndex: stepIndex,
          student: student,
          selectableStudents: selectableStudents,
          dailyByStudent: dailyByStudent,
          isPartialMerge: isPartialMerge,
          auth: auth,
          isAdmin: isAdmin,
          hasNextStudent: hasNextStudent,
        );
      case DailyReportSection.classPerformance:
        return _buildStep4ClassMarks(
          student: student,
          selectableStudents: selectableStudents,
          dailyByStudent: dailyByStudent,
          editableSteps: editableSteps,
          currentStepIndex: stepIndex,
          isPartialMerge: isPartialMerge,
          auth: auth,
          isAdmin: isAdmin,
          hasNextStudent: hasNextStudent,
        );
    }
  }

  Widget _buildPreviousStepButton({
    required VoidCallback? onPressed,
    bool compactHorizontal = false,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: _forestGreen,
        backgroundColor: const Color(0xFFF8FAFC),
        side: BorderSide(
          color: _forestGreen.withValues(alpha: 0.35),
          width: 1.3,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: compactHorizontal ? 14 : 18,
          vertical: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.arrow_back_rounded, size: 18),
            const SizedBox(width: 6),
            Text(
              'Previous',
              style: GoogleFonts.inter(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildEarlierEditableMiniChips(
    List<DailyReportSection> editableSteps,
    int currentStepIndex,
  ) {
    final chips = <Widget>[];
    for (var i = 0; i < currentStepIndex; i++) {
      final sec = editableSteps[i];
      final String? val;
      final String prefix;
      switch (sec) {
        case DailyReportSection.jamath:
          prefix = "Jama'th";
          val = _jamathChoice;
          break;
        case DailyReportSection.haddad:
          prefix = 'Haddad';
          val = _haddadChoice;
          break;
        case DailyReportSection.qirath:
          prefix = "Qira'th";
          val = _qirathChoice;
          break;
        case DailyReportSection.classPerformance:
          continue;
      }
      chips.add(
        _buildMiniStepChip(
          '$prefix: ${val ?? '-'}',
          i,
          maxStep: editableSteps.length - 1,
        ),
      );
    }
    return chips;
  }

  Widget _buildWizardSaveActionBar({
    required StudentModel student,
    required List<StudentModel> selectableStudents,
    required Map<String, StudentDailyReportModel> dailyByStudent,
    required List<DailyReportSection> editableSteps,
    required int currentStepIndex,
    required bool isPartialMerge,
    required AuthProvider auth,
    required bool isAdmin,
    required bool hasNextStudent,
  }) {
    final totalSteps = editableSteps.length;
    final hasPrev = currentStepIndex > 0;
    final saveLabel = _editingDailyId != null
        ? 'Update Daily Report'
        : (isPartialMerge ? 'Merge & Save Report' : 'Save Daily Report');

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 460;
        final previousBtn = hasPrev
            ? _buildPreviousStepButton(
                onPressed: _isSavingDaily
                    ? null
                    : () => _goToStep(
                          currentStepIndex - 1,
                          maxStep: totalSteps - 1,
                        ),
                compactHorizontal: isNarrow,
              )
            : null;

        final saveBtn = ElevatedButton(
          onPressed: _isSavingDaily
              ? null
              : () => _saveDailyReport(
                    student: student,
                    auth: auth,
                    isAdmin: isAdmin,
                    editableSteps: editableSteps,
                    selectableStudents: selectableStudents,
                    dailyByStudent: dailyByStudent,
                  ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _forestGreen,
            foregroundColor: Colors.white,
            padding: EdgeInsets.symmetric(
              horizontal: isNarrow ? 12 : 20,
              vertical: 14,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            elevation: 0,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isSavingDaily)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                else
                  const Icon(Icons.check_rounded, size: 18),
                const SizedBox(width: 6),
                Text(
                  saveLabel,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        );

        final nextStudentBtn = hasNextStudent
            ? OutlinedButton.icon(
                onPressed: _isSavingDaily
                    ? null
                    : () => _saveDailyReport(
                          student: student,
                          auth: auth,
                          isAdmin: isAdmin,
                          editableSteps: editableSteps,
                          selectableStudents: selectableStudents,
                          dailyByStudent: dailyByStudent,
                          advanceToNextStudent: true,
                        ),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text(
                  'Save & Next Student',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _forestGreen,
                  side: const BorderSide(color: _forestGreen, width: 1.4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              )
            : null;

        if (isNarrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (previousBtn != null) ...[
                    previousBtn,
                    const SizedBox(width: 10),
                  ],
                  Expanded(child: saveBtn),
                ],
              ),
              if (nextStudentBtn != null) ...[
                const SizedBox(height: 10),
                nextStudentBtn,
              ],
            ],
          );
        }

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (previousBtn != null) previousBtn,
            saveBtn,
            if (nextStudentBtn != null) nextStudentBtn,
          ],
        );
      },
    );
  }

  Widget _buildActivityStep({
    required String title,
    required String subtitle,
    required String? selectedValue,
    required ValueChanged<String> onSelect,
    VoidCallback? onPrevious,
    required bool isFinalStep,
    required List<DailyReportSection> editableSteps,
    required int currentStepIndex,
    required StudentModel student,
    required List<StudentModel> selectableStudents,
    required Map<String, StudentDailyReportModel> dailyByStudent,
    required bool isPartialMerge,
    required AuthProvider auth,
    required bool isAdmin,
    required bool hasNextStudent,
  }) {
    const optionMeta = <String, ({IconData icon, String desc})>{
      'Done': (
        icon: Icons.task_alt_rounded,
        desc: 'Completed on time cleanly',
      ),
      'Partial': (
        icon: Icons.timelapse_rounded,
        desc: 'Partially attended or completed',
      ),
      'Absent': (
        icon: Icons.cancel_outlined,
        desc: 'Absent without permission',
      ),
      'Medical': (
        icon: Icons.medical_services_outlined,
        desc: 'Excused due to health / medical',
      ),
    };

    final earlierChips = isFinalStep
        ? _buildEarlierEditableMiniChips(editableSteps, currentStepIndex)
        : const <Widget>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: GoogleFonts.inter(
            fontSize: 13,
            color: AppTheme.textSecondary,
          ),
        ),
        if (earlierChips.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: earlierChips),
        ],
        const SizedBox(height: 16),
        ...StudentDailyReportModel.activityOptions.map((option) {
          final isSelected = selectedValue == option;
          final meta = optionMeta[option]!;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onSelect(option),
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _emeraldMint
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? _forestGreen : AppTheme.borderLight,
                      width: isSelected ? 1.8 : 1.1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _forestGreen.withValues(alpha: 0.14)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: isSelected
                                ? _forestGreen.withValues(alpha: 0.25)
                                : AppTheme.borderLight,
                          ),
                        ),
                        child: Icon(
                          meta.icon,
                          size: 20,
                          color:
                              isSelected ? _forestGreen : AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              option,
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: isSelected
                                    ? _forestGreen
                                    : AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              meta.desc,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: isSelected
                                    ? _forestGreen.withValues(alpha: 0.8)
                                    : AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        child: isSelected
                            ? const Icon(
                                Icons.check_circle_rounded,
                                key: ValueKey('checked'),
                                color: _forestGreen,
                                size: 24,
                              )
                            : Icon(
                                Icons.radio_button_unchecked_rounded,
                                key: const ValueKey('unchecked'),
                                color: Colors.grey.shade400,
                                size: 22,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
        if (isFinalStep) ...[
          const SizedBox(height: 8),
          _buildWizardSaveActionBar(
            student: student,
            selectableStudents: selectableStudents,
            dailyByStudent: dailyByStudent,
            editableSteps: editableSteps,
            currentStepIndex: currentStepIndex,
            isPartialMerge: isPartialMerge,
            auth: auth,
            isAdmin: isAdmin,
            hasNextStudent: hasNextStudent,
          ),
        ] else if (onPrevious != null) ...[
          const SizedBox(height: 8),
          _buildPreviousStepButton(onPressed: onPrevious),
        ],
      ],
    );
  }

  Widget _buildStep4ClassMarks({
    required StudentModel student,
    required List<StudentModel> selectableStudents,
    required Map<String, StudentDailyReportModel> dailyByStudent,
    required List<DailyReportSection> editableSteps,
    required int currentStepIndex,
    required bool isPartialMerge,
    required AuthProvider auth,
    required bool isAdmin,
    required bool hasNextStudent,
  }) {
    final activeVal = double.tryParse(_activeCtrl.text.trim());
    final discVal = double.tryParse(_disciplineCtrl.text.trim());
    final prevVal = double.tryParse(_previousLessonCtrl.text.trim());
    final hasAllThree =
        activeVal != null && discVal != null && prevVal != null;
    final previewAvg = hasAllThree
        ? ((activeVal + discVal + prevVal) / 3.0).clamp(0.0, 100.0)
        : null;
    final earlierChips =
        _buildEarlierEditableMiniChips(editableSteps, currentStepIndex);

    return Form(
      key: _dailyStep4FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Class Performance',
                    style: GoogleFonts.outfit(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    'Enter marks out of 100 for each criterion',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              if (previewAvg != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _emeraldMint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Avg: ${previewAvg.toStringAsFixed(1)} / 100',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _forestGreen,
                    ),
                  ),
                ),
            ],
          ),
          if (earlierChips.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: earlierChips),
          ],
          const SizedBox(height: 16),

          _buildScoreInputField(
            controller: _activeCtrl,
            label: 'Active *',
            hint: 'Class participation score (0 - 100)',
            icon: Icons.bolt_rounded,
          ),
          const SizedBox(height: 12),
          _buildScoreInputField(
            controller: _disciplineCtrl,
            label: 'Discipline *',
            hint: 'Adab & classroom conduct score (0 - 100)',
            icon: Icons.verified_user_outlined,
          ),
          const SizedBox(height: 12),
          _buildScoreInputField(
            controller: _previousLessonCtrl,
            label: 'Previous Lesson *',
            hint: 'Revision & lesson mastery score (0 - 100)',
            icon: Icons.menu_book_rounded,
          ),
          const SizedBox(height: 18),

          _buildWizardSaveActionBar(
            student: student,
            selectableStudents: selectableStudents,
            dailyByStudent: dailyByStudent,
            editableSteps: editableSteps,
            currentStepIndex: currentStepIndex,
            isPartialMerge: isPartialMerge,
            auth: auth,
            isAdmin: isAdmin,
            hasNextStudent: hasNextStudent,
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStepChip(
    String label,
    int stepIndex, {
    required int maxStep,
  }) {
    return InkWell(
      onTap: () => _goToStep(stepIndex, maxStep: maxStep),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: _emeraldMint,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _forestGreen.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _forestGreen,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.edit_outlined, size: 12, color: _forestGreen),
          ],
        ),
      ),
    );
  }

  // ==================== WEEKLY SULOOK CARD ====================
  Widget _buildWeeklySulookCard({
    required StudentModel student,
    required List<StudentModel> students,
    required Set<String> reportedIds,
    required AuthProvider auth,
    required bool isAdmin,
    required bool isMobile,
    required List<StudentWeeklySulookModel> allWeeklyReports,
  }) {
    final existingWeekly = _findWeeklyReport(
      allWeeklyReports,
      student.studentId,
      _formatDateKey(_selectedWeekEnd),
    );
    final nextUnreported = _findNextUnreportedStudent(
      students,
      reportedIds,
      afterStudentId: student.studentId,
    );

    if (existingWeekly != null && _editingWeeklyId == null) {
      return _buildAlreadyReportedCard(
        student: student,
        isMobile: isMobile,
        subtitle:
            'Weekly Sulook already submitted for ${student.name} (${_formatWeekLabel(_selectedWeekEnd)}).',
        highlightScoreLabel:
            'Weekly Sulook: ${ReportParseUtils.formatScore(existingWeekly.sulookScore)} / 100',
        remarks: existingWeekly.remarks,
        nextUnreported: nextUnreported,
      );
    }

    final hasNextStudent = nextUnreported != null;
    final parsedSulook = double.tryParse(_sulookScoreCtrl.text.trim());

    return Container(
      padding: EdgeInsets.all(isMobile ? 18 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D4314).withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Form(
        key: _weeklyFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_editingWeeklyId != null) ...[
              _buildEditingBanner(
                label:
                    'Editing Weekly Sulook: ${student.name} (${_formatWeekLabel(_selectedWeekEnd)})',
                onCancel: () => setState(_resetWeeklyForm),
              ),
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _emeraldMint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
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
                        'Weekly Sulook Evaluation',
                        style: GoogleFonts.outfit(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        '${student.name} • Week ${_formatWeekLabel(_selectedWeekEnd)}',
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
                if (parsedSulook != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _emeraldMint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${ReportParseUtils.formatScore(parsedSulook.clamp(0.0, 100.0))} / 100',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: _forestGreen,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            _buildScoreInputField(
              controller: _sulookScoreCtrl,
              label: 'Sulook Score *',
              hint: 'Weekly character & conduct mark (0 - 100)',
              icon: Icons.star_rate_rounded,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _weeklyRemarksCtrl,
              maxLines: 2,
              style: GoogleFonts.inter(fontSize: 13.5),
              decoration: InputDecoration(
                labelText: 'Weekly Remarks (Optional)',
                hintText: 'Character, manners & weekly mentorship feedback...',
                prefixIcon: const Icon(Icons.notes_rounded, color: _forestGreen),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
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
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: hasNextStudent ? null : double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isSavingWeekly
                        ? null
                        : () => _saveWeeklySulook(
                              student: student,
                              auth: auth,
                              isAdmin: isAdmin,
                              visibleStudents: students,
                              reportedIds: reportedIds,
                            ),
                    icon: _isSavingWeekly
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
                      _editingWeeklyId != null
                          ? 'Update Weekly Sulook'
                          : 'Save Weekly Sulook',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _forestGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
                if (hasNextStudent)
                  OutlinedButton.icon(
                    onPressed: _isSavingWeekly
                        ? null
                        : () => _saveWeeklySulook(
                              student: student,
                              auth: auth,
                              isAdmin: isAdmin,
                              visibleStudents: students,
                              reportedIds: reportedIds,
                              advanceToNextStudent: true,
                            ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: Text(
                      'Save & Next Student',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _forestGreen,
                      side: const BorderSide(color: _forestGreen, width: 1.4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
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
      ),
    );
  }

  Widget _buildScoreInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d{0,1})?$')),
      ],
      style: GoogleFonts.outfit(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppTheme.textPrimary,
      ),
      validator: (val) {
        final trimmed = val?.trim() ?? '';
        if (trimmed.isEmpty) return 'Enter a score (0 - 100)';
        final parsed = double.tryParse(trimmed);
        if (parsed == null || parsed < 0 || parsed > 100) {
          return 'Score must be between 0 and 100';
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: _forestGreen, size: 20),
        suffixText: '/ 100',
        suffixStyle: GoogleFonts.inter(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: AppTheme.textMuted,
        ),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.borderLight),
        ),
      ),
    );
  }

  // ==================== SUBMITTED REPORTS LIST ====================
  String _resolveSelectedBatchLabel(List<BatchModel> batches) {
    if (_selectedBatchId == null || _selectedBatchId!.isEmpty) {
      return 'All Active Batches';
    }
    for (final b in batches) {
      if (b.batchId == _selectedBatchId) {
        return b.batchNumber.isNotEmpty
            ? '${b.batchName} (${b.batchNumber})'
            : b.batchName;
      }
    }
    return 'Selected Batch';
  }

  Widget _buildSubmittedReportsSection({
    required List<BatchModel> batches,
    required List<StudentDailyReportModel> allDailyReports,
    required List<StudentWeeklySulookModel> allWeeklyReports,
    required bool isLoading,
    required bool isMobile,
  }) {
    final dateKey = _formatDateKey(_selectedDate);
    final weekKey = _formatDateKey(_selectedWeekEnd);

    final filteredDaily = allDailyReports.where((r) {
      if (_filterReportsBySelectedDate && r.date != dateKey) return false;
      if (_selectedBatchId != null &&
          _selectedBatchId!.isNotEmpty &&
          r.batchId != _selectedBatchId) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final dateCmp = b.date.compareTo(a.date);
        if (dateCmp != 0) return dateCmp;
        return StudentModel.compareRollStrings(
          a.rollNumber,
          a.studentName,
          b.rollNumber,
          b.studentName,
        );
      });

    final filteredWeekly = allWeeklyReports.where((r) {
      if (_filterReportsBySelectedDate && r.weekEndDate != weekKey) {
        return false;
      }
      if (_selectedBatchId != null &&
          _selectedBatchId!.isNotEmpty &&
          r.batchId != _selectedBatchId) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final weekCmp = b.weekEndDate.compareTo(a.weekEndDate);
        if (weekCmp != 0) return weekCmp;
        return StudentModel.compareRollStrings(
          a.rollNumber,
          a.studentName,
          b.rollNumber,
          b.studentName,
        );
      });

    final Map<String, StudentWeeklySulookModel> weeklyByStudentAndWeek = {
      for (final w in allWeeklyReports)
        if (w.weekEndDate == weekKey) w.studentId: w,
    };

    final count = _mode == _ReportSectionMode.daily
        ? filteredDaily.length
        : filteredWeekly.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _mode == _ReportSectionMode.daily
                      ? 'Submitted Daily Reports'
                      : 'Submitted Weekly Sulook',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _emeraldMint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$count',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: _forestGreen,
                    ),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => DailyReportPdfSheet.show(
                    context,
                    selectedDate: _selectedDate,
                    selectedWeekEnd: _selectedWeekEnd,
                    selectedBatchId: _selectedBatchId,
                    batchLabel: _resolveSelectedBatchLabel(batches),
                    initiallyWeeklyTab: _mode == _ReportSectionMode.weeklySulook,
                    allDailyReports: allDailyReports,
                    allWeeklyReports: allWeeklyReports,
                  ),
                  icon: const Icon(
                    Icons.picture_as_pdf_rounded,
                    size: 16,
                    color: _forestGreen,
                  ),
                  label: Text(
                    'Print / PDF',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _forestGreen,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _forestGreen,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: _forestGreen.withValues(alpha: 0.4),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                ChoiceChip(
                  label: Text(
                    _filterReportsBySelectedDate
                        ? (_mode == _ReportSectionMode.daily
                            ? 'Selected Date'
                            : 'Selected Week')
                        : 'All Recent',
                  ),
                  selected: _filterReportsBySelectedDate,
                  selectedColor: _emeraldMint,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _forestGreen,
                  ),
                  onSelected: (val) =>
                      setState(() => _filterReportsBySelectedDate = val),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (isLoading &&
            allDailyReports.isEmpty &&
            allWeeklyReports.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: _forestGreen),
            ),
          )
        else if (count == 0)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.inbox_outlined,
                  size: 36,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(height: 8),
                Text(
                  _mode == _ReportSectionMode.daily
                      ? 'No daily reports recorded for this filter yet.'
                      : 'No weekly Sulook evaluations recorded for this filter yet.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else if (_mode == _ReportSectionMode.daily)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filteredDaily.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final report = filteredDaily[index];
              final linkedWeekly = weeklyByStudentAndWeek[report.studentId];
              return _buildDailyReportCard(report, linkedWeekly, isMobile);
            },
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filteredWeekly.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              return _buildWeeklyReportCard(filteredWeekly[index]);
            },
          ),
      ],
    );
  }

  Widget _buildDailyReportCard(
    StudentDailyReportModel report,
    StudentWeeklySulookModel? linkedWeekly,
    bool isMobile,
  ) {
    final initial = report.studentName.isNotEmpty
        ? report.studentName[0].toUpperCase()
        : 'S';

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: _emeraldMint,
                child: Text(
                  initial,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    color: _forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          report.studentName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        if (report.isPartial)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFFDE68A),
                              ),
                            ),
                            child: Text(
                              'Partial • ${report.completedSectionCount}/4',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF92400E),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      '${report.batchName.isNotEmpty ? report.batchName : 'Batch'}${report.rollNumber.isNotEmpty ? ' • #${report.rollNumber}' : ''} • ${report.date}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 19, color: _forestGreen),
                tooltip: 'Edit Report',
                onPressed: () => _loadDailyReportIntoWizard(report),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: AppTheme.danger,
                ),
                tooltip: 'Delete Report',
                onPressed: () => _confirmDeleteDaily(report),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Status Badges (Jama'th, Haddad & Thasbeeh, Qira'th)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildStatusPill("Jama'th", report.jamath),
              _buildStatusPill('Haddad & Thasbeeh', report.haddadThasbeeh),
              _buildStatusPill("Qira'th", report.qirath),
            ],
          ),
          const SizedBox(height: 12),

          // Class Performance Scores Strip + Weekly Sulook Badge if present
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (report.hasAnyClassMarks) ...[
                  _buildClassMarkChip('Active', report.classActive),
                  _buildClassMarkChip('Discipline', report.classDiscipline),
                  _buildClassMarkChip(
                    'Previous Lesson',
                    report.classPreviousLesson,
                  ),
                ] else
                  Text(
                    'Class Performance: Not Recorded',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted,
                    ),
                  ),
                if (linkedWeekly != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _emeraldMint,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _forestGreen.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      'Sulook: ${ReportParseUtils.formatScore(linkedWeekly.sulookScore)}/100',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _forestGreen,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          if (report.remarks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Note: ${report.remarks}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          if (report.recordedByName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Recorded by ${report.recordedByName}',
              style: GoogleFonts.inter(
                fontSize: 10.5,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWeeklyReportCard(StudentWeeklySulookModel report) {
    final initial = report.studentName.isNotEmpty
        ? report.studentName[0].toUpperCase()
        : 'S';
    final scoreText = ReportParseUtils.formatScore(report.sulookScore);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: _emeraldMint,
                child: Text(
                  initial,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    color: _forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '${report.batchName.isNotEmpty ? report.batchName : 'Batch'}${report.rollNumber.isNotEmpty ? ' • #${report.rollNumber}' : ''} • ${report.weekLabel.isNotEmpty ? report.weekLabel : report.weekEndDate}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _emeraldMint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Sulook: $scoreText / 100',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: _forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 19, color: _forestGreen),
                tooltip: 'Edit Weekly Sulook',
                onPressed: () => _loadWeeklyReportIntoForm(report),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: AppTheme.danger,
                ),
                tooltip: 'Delete Weekly Sulook',
                onPressed: () => _confirmDeleteWeekly(report),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (report.remarks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Remarks: ${report.remarks}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          if (report.recordedByName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Recorded by ${report.recordedByName}',
              style: GoogleFonts.inter(
                fontSize: 10.5,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusPill(String label, String? status) {
    final normalized = status?.trim() ?? '';
    final displayStatus = normalized.isNotEmpty ? normalized : 'Not Recorded';
    late final Color bgColor;
    late final Color textColor;
    switch (displayStatus.toLowerCase()) {
      case 'done':
        bgColor = const Color(0xFFD1FAE5);
        textColor = const Color(0xFF065F46);
        break;
      case 'partial':
        bgColor = const Color(0xFFFEF3C7);
        textColor = const Color(0xFF92400E);
        break;
      case 'absent':
        bgColor = const Color(0xFFFEE2E2);
        textColor = const Color(0xFFB91C1C);
        break;
      case 'medical':
        bgColor = const Color(0xFFE0F2FE);
        textColor = const Color(0xFF0369A1);
        break;
      default:
        bgColor = const Color(0xFFF1F5F9);
        textColor = AppTheme.textMuted;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label: $displayStatus',
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildClassMarkChip(String label, double? score) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary,
          ),
        ),
        Text(
          score != null
              ? '${ReportParseUtils.formatScore(score)}/100'
              : 'Not Recorded',
          style: GoogleFonts.outfit(
            fontSize: score != null ? 12.5 : 11.5,
            fontWeight: FontWeight.bold,
            color: score != null ? _forestGreen : AppTheme.textMuted,
          ),
        ),
      ],
    );
  }
}
