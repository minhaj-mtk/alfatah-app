import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/mark_model.dart';
import '../models/student_model.dart';
import '../models/class_model.dart';
import '../models/batch_model.dart';
import '../services/mark_service.dart';
import '../services/auth_service.dart';

enum MarkEntryMode { batch, single }

/// Helper model for reactive in-memory row editing
class StudentMarkEntry {
  final StudentModel student;
  final TextEditingController marksController;
  final TextEditingController maxMarksController;
  String? existingMarkId;
  double marksObtained;
  double maxMarks;
  String grade;
  double percentage;
  String? errorText;
  bool isModified;

  StudentMarkEntry({
    required this.student,
    required this.marksController,
    required this.maxMarksController,
    this.existingMarkId,
    this.marksObtained = 0.0,
    this.maxMarks = 100.0,
    this.grade = 'F',
    this.percentage = 0.0,
    this.errorText,
    this.isModified = false,
  });

  void dispose() {
    marksController.dispose();
    maxMarksController.dispose();
  }
}

/// Standard 10 SSLC Examination Subjects Template
const List<Map<String, dynamic>> kDefaultSSLCSubjects = [
  {'name': 'First Language Paper 1', 'max': 50.0},
  {'name': 'First Language Paper 2', 'max': 50.0},
  {'name': 'English', 'max': 100.0},
  {'name': 'Hindi', 'max': 50.0},
  {'name': 'Social Science', 'max': 100.0},
  {'name': 'Physics', 'max': 50.0},
  {'name': 'Chemistry', 'max': 50.0},
  {'name': 'Biology', 'max': 50.0},
  {'name': 'Mathematics', 'max': 100.0},
  {'name': 'Information Technology', 'max': 50.0},
];

/// Plus Two Science Subjects Template (6 Subjects)
const List<Map<String, dynamic>> kDefaultPlusTwoScienceSubjects = [
  {'name': 'English', 'max': 100.0},
  {'name': 'Second Language', 'max': 100.0},
  {'name': 'Physics', 'max': 100.0},
  {'name': 'Chemistry', 'max': 100.0},
  {'name': 'Biology', 'max': 100.0},
  {'name': 'Mathematics', 'max': 100.0},
];

/// Plus Two Commerce Subjects Template (6 Subjects)
const List<Map<String, dynamic>> kDefaultPlusTwoCommerceSubjects = [
  {'name': 'English', 'max': 100.0},
  {'name': 'Second Language', 'max': 100.0},
  {'name': 'Accountancy', 'max': 100.0},
  {'name': 'Business Studies', 'max': 100.0},
  {'name': 'Economics', 'max': 100.0},
  {'name': 'Computer Applications / Maths', 'max': 100.0},
];

/// Helper model for dynamic multi-subject entries in external exams (SSLC, etc.)
class ExternalSubjectEntry {
  final TextEditingController subjectController;
  final TextEditingController marksController;
  final TextEditingController maxMarksController;
  double marksObtained;
  double maxMarks;
  String grade;
  double percentage;
  String? errorText;

  ExternalSubjectEntry({
    required this.subjectController,
    required this.marksController,
    required this.maxMarksController,
    this.marksObtained = 0.0,
    this.maxMarks = 100.0,
    this.grade = 'E',
    this.percentage = 0.0,
    this.errorText,
  });

  void dispose() {
    subjectController.dispose();
    marksController.dispose();
    maxMarksController.dispose();
  }
}

/// Configuration model for a subject in Batch-wise Multi-Subject Mode
class BatchSubjectConfig {
  String name;
  double maxMarks;

  BatchSubjectConfig({
    required this.name,
    this.maxMarks = 100.0,
  });

  BatchSubjectConfig copyWith({
    String? name,
    double? maxMarks,
  }) {
    return BatchSubjectConfig(
      name: name ?? this.name,
      maxMarks: maxMarks ?? this.maxMarks,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'max': maxMarks,
  };
}

/// Helper model for a student's full 10-subject marksheet in Batch-wise Mode
class BatchStudentMarksheetEntry {
  final StudentModel student;
  final List<ExternalSubjectEntry> subjectEntries;
  double totalObtained;
  double totalMax;
  double percentage;
  String overallGrade;
  String overallResult;
  bool isExpanded;

  BatchStudentMarksheetEntry({
    required this.student,
    required this.subjectEntries,
    this.totalObtained = 0.0,
    this.totalMax = 0.0,
    this.percentage = 0.0,
    this.overallGrade = 'E',
    this.overallResult = 'Passed',
    this.isExpanded = false,
  });

  void recalculate() {
    double totObt = 0.0;
    double totMax = 0.0;
    for (var s in subjectEntries) {
      totObt += s.marksObtained;
      totMax += s.maxMarks;
    }
    totalObtained = totObt;
    totalMax = totMax;
    if (totMax > 0) {
      percentage = (totObt / totMax) * 100.0;
      overallGrade = MarkModel.calculateGrade(totObt, totMax);
    } else {
      percentage = 0.0;
      overallGrade = 'E';
    }

    final subs = subjectEntries.map((s) => {
      'grade': s.grade,
      'marksObtained': s.marksObtained,
      'maxMarks': s.maxMarks,
    }).toList();
    overallResult = MarkModel.calculateOverallResult(subs);
  }

  void dispose() {
    for (var s in subjectEntries) {
      s.dispose();
    }
  }
}

class MarkProvider extends ChangeNotifier {
  final MarkService _markService = MarkService();

  // ==================== DUAL ENTRY CONFIGURATION ====================
  MarkEntryMode _entryMode = MarkEntryMode.batch;
  String _examCategory = 'internal'; // 'internal' | 'external'
  String _examName = 'Mid-Term';
  final TextEditingController _examNameController =
      TextEditingController(text: 'Mid-Term');
  DateTime _examDate = DateTime.now();
  String _selectedSubject = '';
  double _globalMaxMarks = 100.0;
  final TextEditingController _globalMaxController =
      TextEditingController(text: '100');

  // External / Board Examination State
  final TextEditingController _boardNameController = TextEditingController();
  final TextEditingController _yearOfPassingController =
      TextEditingController(text: DateTime.now().year.toString());
  final List<ExternalSubjectEntry> _externalSubjects = [];
  double _externalTotalObtained = 0.0;
  double _externalTotalMax = 0.0;
  double _externalPercentage = 0.0;
  String _externalOverallGrade = 'E';
  String _externalOverallResult = 'Passed';
  bool _isSavingExternal = false;

  // Mode A: Batch Multi-Subject Marksheets State
  final List<BatchStudentMarksheetEntry> _batchMarksheetEntries = [];
  final List<BatchSubjectConfig> _batchSubjects = [];
  bool _isSavingBatchMarksheets = false;

  // Mode A: Batch-wise state
  BatchModel? _selectedBatch;
  ClassModel? _selectedClass;
  String _selectedExamType = 'Mid-Term';
  List<StudentMarkEntry> _markEntries = [];
  bool _isLoadingClassMarks = false;
  bool _isSavingBatch = false;

  // Mode B: Single student state
  StudentModel? _selectedSingleStudent;
  final TextEditingController _singleMarksController = TextEditingController();
  final TextEditingController _singleRemarksController = TextEditingController();
  double _singleMarksObtained = 0.0;
  String _singleGrade = 'F';
  double _singlePercentage = 0.0;
  String? _singleErrorText;
  bool _isSavingSingle = false;
  bool _isLoadingSingleMark = false;
  String? _singleExistingMarkId;

  // Feedback messages
  String? _sessionSuccessMessage;
  String? _sessionErrorMessage;

  // ==================== ADMIN AUDIT STATE ====================
  List<MarkModel> _allMarks = [];
  StreamSubscription<User?>? _authSub;
  StreamSubscription? _allMarksSub;
  VoidCallback? _unregisterBeforeSignOut;
  String _adminSearchQuery = '';
  String? _adminFilterClassId;
  String? _adminFilterBatchId;
  String? _adminFilterSubject;
  String? _adminFilterExamType;

  // Getters - Configuration & Dual Modes
  MarkEntryMode get entryMode => _entryMode;
  String get examCategory => _examCategory;
  bool get isExternalExam => _examCategory == 'external';
  String get examName => _examName;
  TextEditingController get examNameController => _examNameController;
  DateTime get examDate => _examDate;
  String get selectedSubject => _selectedSubject;
  double get globalMaxMarks => _globalMaxMarks;
  TextEditingController get globalMaxController => _globalMaxController;

  // Getters - External / Board records
  TextEditingController get boardNameController => _boardNameController;
  TextEditingController get yearOfPassingController => _yearOfPassingController;
  List<ExternalSubjectEntry> get externalSubjects => _externalSubjects;
  double get externalTotalObtained => _externalTotalObtained;
  double get externalTotalMax => _externalTotalMax;
  double get externalPercentage => _externalPercentage;
  String get externalOverallGrade => _externalOverallGrade;
  String get externalOverallResult => _externalOverallResult;
  bool get isSavingExternal => _isSavingExternal;
  List<BatchStudentMarksheetEntry> get batchMarksheetEntries => _batchMarksheetEntries;
  List<BatchSubjectConfig> get batchSubjects => _batchSubjects;
  double get batchSubjectsTotalMax {
    double tot = 0.0;
    for (final s in _batchSubjects) {
      tot += s.maxMarks;
    }
    return tot;
  }
  bool get isSavingBatchMarksheets => _isSavingBatchMarksheets;

  // Getters - Mode A
  BatchModel? get selectedBatch => _selectedBatch;
  ClassModel? get selectedClass => _selectedClass;
  String get selectedExamType => _selectedExamType;
  List<StudentMarkEntry> get markEntries => _markEntries;
  bool get isLoadingClassMarks => _isLoadingClassMarks;
  bool get isSavingBatch => _isSavingBatch;

  // Getters - Mode B
  StudentModel? get selectedSingleStudent => _selectedSingleStudent;
  TextEditingController get singleMarksController => _singleMarksController;
  TextEditingController get singleRemarksController => _singleRemarksController;
  double get singleMarksObtained => _singleMarksObtained;
  String get singleGrade => _singleGrade;
  double get singlePercentage => _singlePercentage;
  String? get singleErrorText => _singleErrorText;
  bool get isSavingSingle => _isSavingSingle;
  bool get isLoadingSingleMark => _isLoadingSingleMark;

  // Feedback getters
  String? get sessionSuccessMessage => _sessionSuccessMessage;
  String? get sessionErrorMessage => _sessionErrorMessage;

  // Admin getters
  List<MarkModel> get allMarks => _allMarks;
  String get adminSearchQuery => _adminSearchQuery;
  String? get adminFilterClassId => _adminFilterClassId;
  String? get adminFilterBatchId => _adminFilterBatchId;
  String? get adminFilterSubject => _adminFilterSubject;
  String? get adminFilterExamType => _adminFilterExamType;

  MarkProvider() {
    _listenToAllMarks();
  }

  void _listenToAllMarks() {
    try {
      _unregisterBeforeSignOut?.call();
      _unregisterBeforeSignOut = AuthService.registerBeforeSignOut(() {
        _syncMarksListener(null);
      });
      _syncMarksListener(FirebaseAuth.instance.currentUser);
      _authSub?.cancel();
      _authSub = FirebaseAuth.instance.authStateChanges().listen(
        _syncMarksListener,
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _syncMarksListener(User? user) {
    _allMarksSub?.cancel();
    _allMarksSub = null;

    if (user == null || user.isAnonymous) {
      if (_allMarks.isNotEmpty) {
        _allMarks = [];
        notifyListeners();
      }
      return;
    }

    _allMarksSub = _markService.getAllMarksStream().listen(
      (data) {
        _allMarks = data;
        notifyListeners();
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _unregisterBeforeSignOut?.call();
    _authSub?.cancel();
    _allMarksSub?.cancel();
    _globalMaxController.dispose();
    _singleMarksController.dispose();
    _singleRemarksController.dispose();
    _examNameController.dispose();
    _boardNameController.dispose();
    _yearOfPassingController.dispose();
    for (var entry in _markEntries) {
      entry.dispose();
    }
    for (var entry in _externalSubjects) {
      entry.dispose();
    }
    for (var entry in _batchMarksheetEntries) {
      entry.dispose();
    }
    super.dispose();
  }

  // ==================== CONFIGURATION CONTROLS ====================
  void setEntryMode(MarkEntryMode mode) {
    _entryMode = mode;
    _sessionErrorMessage = null;
    _sessionSuccessMessage = null;
    notifyListeners();
  }

  void setExamCategory(String category, [List<StudentModel>? allStudents]) {
    _examCategory = category;
    if (_examCategory == 'external') {
      if (_externalSubjects.isEmpty || _examName.toUpperCase().contains('SSLC')) {
        loadSSLCTemplate();
      }
      if (_examName == 'Mid-Term' || _examName == 'Unit Test 1') {
        _examName = 'SSLC Board Exam';
        _examNameController.text = 'SSLC Board Exam';
      }
      if (allStudents != null && (_selectedBatch != null || _selectedClass != null)) {
        loadBatchMarksheets(allStudents);
      }
    } else {
      if (_examName == 'SSLC Board Exam') {
        _examName = 'Mid-Term';
        _examNameController.text = 'Mid-Term';
      }
      if (allStudents != null && (_selectedBatch != null || _selectedClass != null)) {
        _loadClassStudentsAndMarks(allStudents);
      }
    }
    _sessionErrorMessage = null;
    _sessionSuccessMessage = null;
    notifyListeners();
  }

  void setExamName(String exam, List<StudentModel> allStudents) {
    _examName = exam;
    if (_examNameController.text != exam) {
      _examNameController.text = exam;
    }
    _selectedExamType = exam;
    if (_entryMode == MarkEntryMode.batch) {
      if (_selectedClass != null || _selectedBatch != null) {
        _loadClassStudentsAndMarks(allStudents);
      }
    } else if (_selectedSingleStudent != null && !isExternalExam) {
      _loadSingleStudentMark(_selectedSingleStudent!);
    }
    notifyListeners();
  }

  void onExamNameChanged(String exam, List<StudentModel> allStudents) {
    _examName = exam;
    if (_examNameController.text != exam) {
      _examNameController.text = exam;
    }
    _selectedExamType = exam;
    if (_entryMode == MarkEntryMode.batch) {
      if (_selectedClass != null || _selectedBatch != null) {
        _loadClassStudentsAndMarks(allStudents);
      }
    } else if (_selectedSingleStudent != null && !isExternalExam) {
      _loadSingleStudentMark(_selectedSingleStudent!);
    }
    notifyListeners();
  }

  void setExamDate(DateTime date) {
    _examDate = date;
    notifyListeners();
  }

  void setSelectedSubject(String subject, List<StudentModel> allStudents) {
    _selectedSubject = subject;
    if (_entryMode == MarkEntryMode.batch) {
      if (_selectedClass != null || _selectedBatch != null) {
        _loadClassStudentsAndMarks(allStudents);
      }
    } else if (_selectedSingleStudent != null) {
      _loadSingleStudentMark(_selectedSingleStudent!);
    }
    notifyListeners();
  }

  void updateGlobalMaxMarks(double newMax) {
    if (newMax <= 0) return;
    _globalMaxMarks = newMax;
    _globalMaxController.text = newMax.toInt() == newMax
        ? newMax.toInt().toString()
        : newMax.toString();

    for (var entry in _markEntries) {
      entry.maxMarks = newMax;
      entry.maxMarksController.text = _globalMaxController.text;
      if (entry.marksObtained < 0) {
        entry.errorText = 'Cannot be negative';
      } else if (entry.marksObtained > entry.maxMarks) {
        entry.errorText =
            'Max is ${newMax.toInt() == newMax ? newMax.toInt() : newMax}';
      } else {
        entry.errorText = null;
      }
      _recalculateEntry(entry);
    }

    if (_singleMarksController.text.isNotEmpty) {
      onSingleMarksChanged(_singleMarksController.text);
    }
    notifyListeners();
  }

  // ==================== MODE A: BATCH-WISE SESSION MANAGEMENT ====================
  void setSelectedBatch(BatchModel? batch, List<StudentModel> allStudents) {
    _selectedBatch = batch;
    _selectedClass = null;
    if (batch != null) {
      if (isExternalExam) {
        loadBatchMarksheets(allStudents);
      } else {
        _loadClassStudentsAndMarks(allStudents);
      }
    } else {
      _disposeCurrentEntries();
      _markEntries = [];
      for (var entry in _batchMarksheetEntries) {
        entry.dispose();
      }
      _batchMarksheetEntries.clear();
      notifyListeners();
    }
  }

  void setSelectedClass(ClassModel? classModel, List<StudentModel> allStudents) {
    _selectedClass = classModel;
    _selectedBatch = null;
    if (classModel != null) {
      if (_selectedSubject.isEmpty) {
        _selectedSubject = classModel.subject;
      }
      if (isExternalExam) {
        loadBatchMarksheets(allStudents);
      } else {
        _loadClassStudentsAndMarks(allStudents);
      }
    } else {
      _disposeCurrentEntries();
      _markEntries = [];
      for (var entry in _batchMarksheetEntries) {
        entry.dispose();
      }
      _batchMarksheetEntries.clear();
      notifyListeners();
    }
  }

  Future<void> _loadClassStudentsAndMarks(List<StudentModel> allStudents) async {
    if (_selectedClass == null && _selectedBatch == null) return;

    _isLoadingClassMarks = true;
    _sessionErrorMessage = null;
    _sessionSuccessMessage = null;
    notifyListeners();

    try {
      final String batchId = _selectedClass?.batchId ?? _selectedBatch?.batchId ?? '';
      final String batchName = _selectedClass?.batchName ?? _selectedBatch?.batchName ?? '';

      // Filter students belonging to this batch and sort strictly by Roll Number ascending
      final students = allStudents
          .where((s) =>
              s.status == 'active' &&
              (s.batchId == batchId ||
                  (batchName.isNotEmpty && s.batchName.toLowerCase() == batchName.toLowerCase())))
          .toList()
        ..sort(StudentModel.compareByRollNumber);

      final classId = _selectedClass?.classId ?? batchId;
      final subject = _selectedSubject.isNotEmpty
          ? _selectedSubject
          : (_selectedClass?.subject ?? '');

      // Fetch any existing saved marks for this class/batch, subject, and examName
      final existingMarks = await _markService.fetchMarksForClassAndExam(
        classId: classId,
        subject: subject,
        examType: _examName,
      );

      final Map<String, MarkModel> markByStudent = {
        for (var m in existingMarks) m.studentId: m,
      };

      _disposeCurrentEntries();
      _markEntries = [];

      for (var student in students) {
        final existing = markByStudent[student.studentId];
        final double marks = existing?.marksObtained ?? 0.0;
        final double max = existing?.maxMarks ?? _globalMaxMarks;
        final String marksText = existing != null
            ? (marks.toInt() == marks ? marks.toInt().toString() : marks.toString())
            : '';
        final String maxText = max.toInt() == max ? max.toInt().toString() : max.toString();

        final entry = StudentMarkEntry(
          student: student,
          marksController: TextEditingController(text: marksText),
          maxMarksController: TextEditingController(text: maxText),
          existingMarkId: existing?.markId,
          marksObtained: marks,
          maxMarks: max,
          grade: existing?.grade ?? MarkModel.calculateGrade(marks, max),
          percentage: max > 0 ? (marks / max) * 100.0 : 0.0,
          isModified: false,
        );

        _markEntries.add(entry);
      }
    } catch (e) {
      _sessionErrorMessage = 'Failed to load marks: $e';
    } finally {
      _isLoadingClassMarks = false;
      notifyListeners();
    }
  }

  void _disposeCurrentEntries() {
    for (var entry in _markEntries) {
      entry.dispose();
    }
  }

  /// Real-time listener when marks are typed for a student
  void onMarksChanged(String studentId, String value) {
    final index = _markEntries.indexWhere((e) => e.student.studentId == studentId);
    if (index == -1) return;

    final entry = _markEntries[index];
    entry.isModified = true;

    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      entry.marksObtained = 0.0;
      entry.errorText = null;
      _recalculateEntry(entry);
      notifyListeners();
      return;
    }

    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      entry.errorText = 'Invalid number';
      notifyListeners();
      return;
    }

    if (parsed < 0) {
      entry.errorText = 'Cannot be negative';
    } else if (parsed > entry.maxMarks) {
      entry.errorText = 'Max is ${entry.maxMarks.toInt() == entry.maxMarks ? entry.maxMarks.toInt() : entry.maxMarks}';
    } else {
      entry.errorText = null;
    }

    entry.marksObtained = parsed;
    _recalculateEntry(entry);
    notifyListeners();
  }

  /// Real-time listener if individual max marks are altered
  void onMaxMarksChanged(String studentId, String value) {
    final index = _markEntries.indexWhere((e) => e.student.studentId == studentId);
    if (index == -1) return;

    final entry = _markEntries[index];
    entry.isModified = true;

    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed <= 0) {
      entry.errorText = 'Max must be > 0';
      notifyListeners();
      return;
    }

    entry.maxMarks = parsed;
    if (entry.marksObtained > entry.maxMarks) {
      entry.errorText = 'Exceeds max marks';
    } else {
      entry.errorText = null;
    }

    _recalculateEntry(entry);
    notifyListeners();
  }

  void _recalculateEntry(StudentMarkEntry entry) {
    if (entry.maxMarks > 0) {
      entry.percentage = (entry.marksObtained / entry.maxMarks) * 100.0;
      entry.grade = MarkModel.calculateGrade(entry.marksObtained, entry.maxMarks);
    } else {
      entry.percentage = 0.0;
      entry.grade = 'N/A';
    }
  }

  /// Batch Save all student marks with a single click via Firestore WriteBatch
  Future<bool> saveBatchMarks({required String updatedBy}) async {
    if (_selectedClass == null && _selectedBatch == null) {
      _sessionErrorMessage = 'No batch or class selected.';
      notifyListeners();
      return false;
    }

    if (_markEntries.isEmpty) {
      _sessionErrorMessage = 'No active students found in the selected batch.';
      notifyListeners();
      return false;
    }

    final subject = _selectedSubject.isNotEmpty
        ? _selectedSubject
        : (_selectedClass?.subject ?? '');
    if (subject.trim().isEmpty) {
      _sessionErrorMessage = 'Please specify or select a subject before saving.';
      notifyListeners();
      return false;
    }

    // Check for validation errors
    final hasErrors = _markEntries.any((e) => e.errorText != null);
    if (hasErrors) {
      _sessionErrorMessage = 'Please fix validation errors before saving.';
      notifyListeners();
      return false;
    }

    try {
      _isSavingBatch = true;
      _sessionErrorMessage = null;
      _sessionSuccessMessage = null;
      notifyListeners();

      final String batchName = _selectedBatch?.batchName ??
          (_selectedClass?.batchName.isNotEmpty == true
              ? _selectedClass!.batchName
              : (_selectedClass?.batchNumber ?? ''));
      final String classId = _selectedClass?.classId ?? _selectedBatch?.batchId ?? '';

      final String enteredExam = _examName.trim().isNotEmpty
          ? _examName.trim()
          : _examNameController.text.trim();
      final String effectiveExam = enteredExam.isNotEmpty ? enteredExam : 'Examination Result';
      final String effectiveBoard = _boardNameController.text.trim();

      final List<MarkModel> marksToSave = [];

      for (var entry in _markEntries) {
        final docId = entry.existingMarkId ??
            MarkModel.generateMarkId(
              classId: classId.isNotEmpty ? classId : entry.student.batchId,
              studentId: entry.student.studentId,
              subject: subject,
              examType: effectiveExam,
            );

        marksToSave.add(
          MarkModel(
            markId: docId,
            studentId: entry.student.studentId,
            studentName: entry.student.name,
            rollNo: entry.student.rollNumber,
            classId: classId.isNotEmpty ? classId : entry.student.batchId,
            section: batchName.isNotEmpty ? batchName : entry.student.batchName,
            batch: batchName.isNotEmpty ? batchName : entry.student.batchName,
            subject: subject,
            examName: effectiveExam,
            examinationName: effectiveExam,
            examType: effectiveExam,
            examDate: _examDate,
            marksObtained: entry.marksObtained,
            maxMarks: entry.maxMarks,
            grade: entry.grade,
            entryMode: 'batch',
            remarks: '',
            isExternal: isExternalExam,
            examCategory: _examCategory,
            boardName: effectiveBoard,
            institutionName: effectiveBoard,
            board: effectiveBoard,
            yearOfPassing: _yearOfPassingController.text.trim(),
            updatedBy: updatedBy,
            updatedAt: DateTime.now(),
          ),
        );
      }

      await _markService.saveBatchMarks(marksToSave);

      // Reset modification flags
      for (var entry in _markEntries) {
        entry.isModified = false;
      }

      _sessionSuccessMessage = 'All marks saved successfully for $batchName!';
      return true;
    } catch (e) {
      _sessionErrorMessage = 'Failed to save marks: $e';
      return false;
    } finally {
      _isSavingBatch = false;
      notifyListeners();
    }
  }

  // ==================== MODE B: SINGLE STUDENT SESSION MANAGEMENT ====================
  Future<void> selectSingleStudent(StudentModel? student) async {
    _selectedSingleStudent = student;
    _sessionErrorMessage = null;
    _sessionSuccessMessage = null;
    if (student == null) {
      _singleExistingMarkId = null;
      _singleMarksObtained = 0.0;
      _singleMarksController.clear();
      _singleRemarksController.clear();
      _singleGrade = 'F';
      _singlePercentage = 0.0;
      _singleErrorText = null;
      notifyListeners();
      return;
    }

    await _loadSingleStudentMark(student);
  }

  Future<void> _loadSingleStudentMark(StudentModel student) async {
    _isLoadingSingleMark = true;
    _sessionErrorMessage = null;
    notifyListeners();

    try {
      final existing = await _markService.fetchSingleStudentMark(
        studentId: student.studentId,
        subject: _selectedSubject,
        examName: _examName,
      );

      if (existing != null) {
        _singleExistingMarkId = existing.markId;
        _singleMarksObtained = existing.marksObtained;
        _singleMarksController.text = existing.marksObtained.toInt() == existing.marksObtained
            ? existing.marksObtained.toInt().toString()
            : existing.marksObtained.toString();
        _singleRemarksController.text = existing.remarks;
        _singleGrade = existing.grade;
        _singlePercentage = existing.percentage;
        _singleErrorText = null;
      } else {
        _singleExistingMarkId = null;
        _singleMarksObtained = 0.0;
        _singleMarksController.clear();
        _singleRemarksController.clear();
        _singleGrade = 'F';
        _singlePercentage = 0.0;
        _singleErrorText = null;
      }
    } catch (e) {
      _sessionErrorMessage = 'Failed to load student mark: $e';
    } finally {
      _isLoadingSingleMark = false;
      notifyListeners();
    }
  }

  void onSingleMarksChanged(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _singleMarksObtained = 0.0;
      _singleErrorText = null;
      _singlePercentage = 0.0;
      _singleGrade = 'F';
      notifyListeners();
      return;
    }

    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      _singleErrorText = 'Invalid number';
      notifyListeners();
      return;
    }

    if (parsed < 0) {
      _singleErrorText = 'Cannot be negative';
    } else if (parsed > _globalMaxMarks) {
      _singleErrorText = 'Exceeds max (${_globalMaxMarks.toInt() == _globalMaxMarks ? _globalMaxMarks.toInt() : _globalMaxMarks})';
    } else {
      _singleErrorText = null;
    }

    _singleMarksObtained = parsed;
    if (_globalMaxMarks > 0) {
      _singlePercentage = (parsed / _globalMaxMarks) * 100.0;
      _singleGrade = MarkModel.calculateGrade(parsed, _globalMaxMarks);
    }
    notifyListeners();
  }

  Future<bool> saveSingleMark({required String updatedBy}) async {
    if (_selectedSingleStudent == null) {
      _sessionErrorMessage = 'Please select a student first.';
      notifyListeners();
      return false;
    }

    if (_selectedSubject.trim().isEmpty) {
      _sessionErrorMessage = 'Please specify or select a subject.';
      notifyListeners();
      return false;
    }

    if (_singleErrorText != null) {
      _sessionErrorMessage = _singleErrorText;
      notifyListeners();
      return false;
    }

    try {
      _isSavingSingle = true;
      _sessionErrorMessage = null;
      _sessionSuccessMessage = null;
      notifyListeners();

      final student = _selectedSingleStudent!;
      final batchName = student.batchName.isNotEmpty
          ? student.batchName
          : (_selectedBatch?.batchName ?? _selectedClass?.batchName ?? '');
      final classId = _selectedClass?.classId ?? student.batchId;

      final String enteredExam = _examName.trim().isNotEmpty
          ? _examName.trim()
          : _examNameController.text.trim();
      final String effectiveExam = enteredExam.isNotEmpty ? enteredExam : 'Examination Result';
      final String effectiveBoard = _boardNameController.text.trim();

      final docId = _singleExistingMarkId ??
          MarkModel.generateMarkId(
            classId: classId,
            studentId: student.studentId,
            subject: _selectedSubject,
            examType: effectiveExam,
          );

      final mark = MarkModel(
        markId: docId,
        studentId: student.studentId,
        studentName: student.name,
        rollNo: student.rollNumber,
        classId: classId,
        section: batchName,
        batch: batchName,
        subject: _selectedSubject,
        examName: effectiveExam,
        examinationName: effectiveExam,
        examType: effectiveExam,
        examDate: _examDate,
        marksObtained: _singleMarksObtained,
        maxMarks: _globalMaxMarks,
        grade: _singleGrade,
        entryMode: 'single',
        remarks: _singleRemarksController.text.trim(),
        isExternal: isExternalExam,
        examCategory: _examCategory,
        boardName: effectiveBoard,
        institutionName: effectiveBoard,
        board: effectiveBoard,
        yearOfPassing: _yearOfPassingController.text.trim(),
        updatedBy: updatedBy,
        updatedAt: DateTime.now(),
      );

      await _markService.saveOrUpdateMark(mark);
      _singleExistingMarkId = docId;

      _sessionSuccessMessage = 'Mark for ${student.name} saved successfully!';
      return true;
    } catch (e) {
      _sessionErrorMessage = 'Failed to save student mark: $e';
      return false;
    } finally {
      _isSavingSingle = false;
      notifyListeners();
    }
  }

  // ==================== EXTERNAL / BOARD QUALIFICATIONS (SSLC, ETC.) ====================
  void addExternalSubject({String initialSubject = '', double defaultMax = 100.0}) {
    final subCtrl = TextEditingController(text: initialSubject);
    final marksCtrl = TextEditingController();
    final maxCtrl = TextEditingController(
      text: defaultMax.toInt() == defaultMax ? defaultMax.toInt().toString() : defaultMax.toString(),
    );

    final entry = ExternalSubjectEntry(
      subjectController: subCtrl,
      marksController: marksCtrl,
      maxMarksController: maxCtrl,
      maxMarks: defaultMax,
    );

    _externalSubjects.add(entry);
    recalculateExternalTotals();
    notifyListeners();
  }

  void removeExternalSubject(int index) {
    if (index >= 0 && index < _externalSubjects.length) {
      _externalSubjects[index].dispose();
      _externalSubjects.removeAt(index);
      recalculateExternalTotals();
      notifyListeners();
    }
  }

  void onExternalSubjectNameChanged(int index, String value) {
    notifyListeners();
  }

  void onExternalSubjectMarkChanged(int index, String value) {
    if (index < 0 || index >= _externalSubjects.length) return;
    final entry = _externalSubjects[index];
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      entry.marksObtained = 0.0;
      entry.errorText = null;
      entry.percentage = 0.0;
      entry.grade = 'F';
      recalculateExternalTotals();
      notifyListeners();
      return;
    }

    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      entry.errorText = 'Invalid';
    } else if (parsed < 0) {
      entry.errorText = 'Negative';
    } else if (parsed > entry.maxMarks) {
      entry.errorText = '> ${entry.maxMarks.toInt()}';
    } else {
      entry.errorText = null;
      entry.marksObtained = parsed;
    }

    if (entry.maxMarks > 0) {
      entry.percentage = (entry.marksObtained / entry.maxMarks) * 100.0;
      entry.grade = MarkModel.calculateGrade(entry.marksObtained, entry.maxMarks);
    }
    recalculateExternalTotals();
    notifyListeners();
  }

  void onExternalSubjectMaxChanged(int index, String value) {
    if (index < 0 || index >= _externalSubjects.length) return;
    final entry = _externalSubjects[index];
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed <= 0) {
      entry.errorText = '>0 required';
    } else {
      entry.maxMarks = parsed;
      if (entry.marksObtained > entry.maxMarks) {
        entry.errorText = '> max';
      } else {
        entry.errorText = null;
      }
      entry.percentage = (entry.marksObtained / entry.maxMarks) * 100.0;
      entry.grade = MarkModel.calculateGrade(entry.marksObtained, entry.maxMarks);
    }
    recalculateExternalTotals();
    notifyListeners();
  }

  void recalculateExternalTotals() {
    double totalObtained = 0.0;
    double totalMax = 0.0;
    for (var s in _externalSubjects) {
      totalObtained += s.marksObtained;
      totalMax += s.maxMarks;
    }
    _externalTotalObtained = totalObtained;
    _externalTotalMax = totalMax;
    if (totalMax > 0) {
      _externalPercentage = (totalObtained / totalMax) * 100.0;
      _externalOverallGrade = MarkModel.calculateGrade(totalObtained, totalMax);
    } else {
      _externalPercentage = 0.0;
      _externalOverallGrade = 'F';
    }

    final subs = _externalSubjects.map((s) => {
      'grade': s.grade,
      'marksObtained': s.marksObtained,
      'maxMarks': s.maxMarks,
    }).toList();
    _externalOverallResult = MarkModel.calculateOverallResult(subs);
  }

  Future<bool> saveExternalQualification({required String updatedBy}) async {
    if (_selectedSingleStudent == null) {
      _sessionErrorMessage = 'Please select a student for this external record.';
      notifyListeners();
      return false;
    }

    final String enteredExam = _examName.trim().isNotEmpty
        ? _examName.trim()
        : _examNameController.text.trim();
    final String examName = enteredExam.isNotEmpty ? enteredExam : 'Examination Result';
    final String effectiveBoard = _boardNameController.text.trim();

    if (examName.isEmpty) {
      _sessionErrorMessage = 'Please enter an Examination Name (e.g. SSLC, Plus Two).';
      notifyListeners();
      return false;
    }

    if (_externalSubjects.isEmpty) {
      _sessionErrorMessage = 'Please add at least one subject.';
      notifyListeners();
      return false;
    }

    for (var s in _externalSubjects) {
      if (s.subjectController.text.trim().isEmpty) {
        _sessionErrorMessage = 'Every row must have a Subject Name.';
        notifyListeners();
        return false;
      }
      if (s.errorText != null) {
        _sessionErrorMessage = 'Please fix subject mark errors before saving.';
        notifyListeners();
        return false;
      }
    }

    try {
      _isSavingExternal = true;
      _sessionErrorMessage = null;
      _sessionSuccessMessage = null;
      notifyListeners();

      final student = _selectedSingleStudent!;
      final batchName = student.batchName.isNotEmpty
          ? student.batchName
          : (_selectedBatch?.batchName ?? _selectedClass?.batchName ?? '');
      final classId = _selectedClass?.classId ?? student.batchId;

      final subjectsList = _externalSubjects.map((s) => {
        'name': s.subjectController.text.trim(),
        'subject': s.subjectController.text.trim(),
        'marksObtained': s.marksObtained,
        'maxMarks': s.maxMarks,
        'grade': s.grade,
        'percentage': s.percentage,
      }).toList();

      final cleanExam = examName.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
      final docId = '${student.studentId}_ext_$cleanExam';

      final qualificationMark = MarkModel(
        markId: docId,
        studentId: student.studentId,
        studentName: student.name,
        rollNo: student.rollNumber,
        classId: classId,
        section: batchName,
        batch: batchName,
        subject: 'Overall / Multiple',
        examName: examName,
        examinationName: examName,
        examType: examName,
        examDate: _examDate,
        marksObtained: _externalTotalObtained,
        maxMarks: _externalTotalMax,
        totalMarks: _externalTotalObtained,
        totalMaxMarks: _externalTotalMax,
        overallPercentage: _externalPercentage,
        grade: _externalOverallGrade,
        overallGrade: _externalOverallGrade,
        overallResult: _externalOverallResult,
        entryMode: 'single',
        remarks: _singleRemarksController.text.trim(),
        isExternal: true,
        examCategory: 'external',
        boardName: effectiveBoard,
        institutionName: effectiveBoard,
        board: effectiveBoard,
        yearOfPassing: _yearOfPassingController.text.trim(),
        subjects: subjectsList,
        updatedBy: updatedBy,
        updatedAt: DateTime.now(),
      );

      await _markService.saveOrUpdateMark(qualificationMark);
      _sessionSuccessMessage = 'External qualification "$examName" saved successfully for ${student.name}!';
      return true;
    } catch (e) {
      _sessionErrorMessage = 'Failed to save external qualification: $e';
      return false;
    } finally {
      _isSavingExternal = false;
      notifyListeners();
    }
  }

  void resetExternalForm() {
    _boardNameController.clear();
    _yearOfPassingController.text = DateTime.now().year.toString();
    _singleRemarksController.clear();
    for (var s in _externalSubjects) {
      s.dispose();
    }
    _externalSubjects.clear();
    _externalTotalObtained = 0.0;
    _externalTotalMax = 0.0;
    _externalPercentage = 0.0;
    _externalOverallGrade = 'F';
    _externalOverallResult = 'Passed';
    notifyListeners();
  }

  /// Completely clear all external subject rows (Single Student Mode)
  void clearAllExternalSubjects() {
    for (var s in _externalSubjects) {
      s.dispose();
    }
    _externalSubjects.clear();
    _externalTotalObtained = 0.0;
    _externalTotalMax = 0.0;
    _externalPercentage = 0.0;
    _externalOverallGrade = 'F';
    _externalOverallResult = 'Passed';
    recalculateExternalTotals();
    notifyListeners();
  }

  /// Load a specific subjects preset template into Single Student mode
  void loadExternalSubjectsTemplate(List<Map<String, dynamic>> template) {
    for (var s in _externalSubjects) {
      s.dispose();
    }
    _externalSubjects.clear();

    for (final sub in template) {
      final name = sub['name'] as String;
      final max = (sub['max'] as num).toDouble();

      final subCtrl = TextEditingController(text: name);
      final marksCtrl = TextEditingController();
      final maxCtrl = TextEditingController(
        text: max.toInt() == max ? max.toInt().toString() : max.toString(),
      );

      _externalSubjects.add(
        ExternalSubjectEntry(
          subjectController: subCtrl,
          marksController: marksCtrl,
          maxMarksController: maxCtrl,
          maxMarks: max,
        ),
      );
    }

    recalculateExternalTotals();
    notifyListeners();
  }

  /// Load standard 10 SSLC subjects preset into Single Student mode
  void loadSSLCTemplate() {
    loadExternalSubjectsTemplate(kDefaultSSLCSubjects);
  }

  /// Load batch students and initialize their multi-subject marksheets
  Future<void> loadBatchMarksheets(List<StudentModel> allStudents) async {
    if (_selectedClass == null && _selectedBatch == null) return;

    _isLoadingClassMarks = true;
    _sessionErrorMessage = null;
    _sessionSuccessMessage = null;
    notifyListeners();

    try {
      final String batchId = _selectedClass?.batchId ?? _selectedBatch?.batchId ?? '';
      final String batchName = _selectedClass?.batchName ?? _selectedBatch?.batchName ?? '';

      final students = allStudents
          .where((s) =>
              s.status == 'active' &&
              (s.batchId == batchId ||
                  (batchName.isNotEmpty && s.batchName.toLowerCase() == batchName.toLowerCase())))
          .toList()
        ..sort(StudentModel.compareByRollNumber);

      for (var entry in _batchMarksheetEntries) {
        entry.dispose();
      }
      _batchMarksheetEntries.clear();
      _batchSubjects.clear();

      final cleanExam = _examName.toLowerCase().replaceAll(RegExp(r'\s+'), '_');

      // 1. Fetch existing marks to see if subjects have already been customized/saved for this batch exam
      final Map<String, MarkModel> existingMarksMap = {};
      List<Map<String, dynamic>> savedSubjectsTemplate = [];

      for (final student in students) {
        final docId = '${student.studentId}_ext_$cleanExam';
        final existingMark = await _markService.getMarkById(docId);
        if (existingMark != null) {
          existingMarksMap[student.studentId] = existingMark;
          if (savedSubjectsTemplate.isEmpty && existingMark.subjects.isNotEmpty) {
            savedSubjectsTemplate = existingMark.subjects;
          }
        }
      }

      // 2. Setup initial _batchSubjects
      if (savedSubjectsTemplate.isNotEmpty) {
        for (final sMap in savedSubjectsTemplate) {
          final sName = sMap['name']?.toString() ?? sMap['subject']?.toString() ?? '';
          final sMax = (sMap['maxMarks'] is num)
              ? (sMap['maxMarks'] as num).toDouble()
              : (double.tryParse(sMap['maxMarks']?.toString() ?? '100') ?? 100.0);
          if (sName.isNotEmpty) {
            _batchSubjects.add(BatchSubjectConfig(name: sName, maxMarks: sMax));
          }
        }
      } else {
        // Fallback default template: 10 SSLC subjects
        for (final templateSub in kDefaultSSLCSubjects) {
          _batchSubjects.add(
            BatchSubjectConfig(
              name: templateSub['name'] as String,
              maxMarks: (templateSub['max'] as num).toDouble(),
            ),
          );
        }
      }

      // 3. Populate student marksheets based on current _batchSubjects
      for (final student in students) {
        final existingMark = existingMarksMap[student.studentId];
        final Map<String, Map<String, dynamic>> studentSavedSubMap = {};
        if (existingMark != null) {
          for (final sm in existingMark.subjects) {
            final n = (sm['name']?.toString() ?? sm['subject']?.toString() ?? '').toLowerCase().trim();
            if (n.isNotEmpty) {
              studentSavedSubMap[n] = sm;
            }
          }
        }

        List<ExternalSubjectEntry> studentSubs = [];
        for (final bSub in _batchSubjects) {
          final match = studentSavedSubMap[bSub.name.toLowerCase().trim()];
          double sObt = 0.0;
          String initialText = '';
          String initialGrade = 'E';

          if (match != null) {
            sObt = (match['marksObtained'] is num)
                ? (match['marksObtained'] as num).toDouble()
                : (double.tryParse(match['marksObtained']?.toString() ?? '0') ?? 0.0);
            initialText = sObt.toInt() == sObt ? sObt.toInt().toString() : sObt.toString();
            initialGrade = match['grade']?.toString() ?? MarkModel.calculateGrade(sObt, bSub.maxMarks);
          }

          final subCtrl = TextEditingController(text: bSub.name);
          final marksCtrl = TextEditingController(text: initialText);
          final maxCtrl = TextEditingController(
            text: bSub.maxMarks.toInt() == bSub.maxMarks ? bSub.maxMarks.toInt().toString() : bSub.maxMarks.toString(),
          );

          studentSubs.add(
            ExternalSubjectEntry(
              subjectController: subCtrl,
              marksController: marksCtrl,
              maxMarksController: maxCtrl,
              marksObtained: sObt,
              maxMarks: bSub.maxMarks,
              grade: initialGrade,
              percentage: bSub.maxMarks > 0 ? (sObt / bSub.maxMarks) * 100.0 : 0.0,
            ),
          );
        }

        final bEntry = BatchStudentMarksheetEntry(
          student: student,
          subjectEntries: studentSubs,
        );
        bEntry.recalculate();
        _batchMarksheetEntries.add(bEntry);
      }
    } catch (e) {
      _sessionErrorMessage = 'Failed to load batch marksheets: $e';
    } finally {
      _isLoadingClassMarks = false;
      notifyListeners();
    }
  }

  /// Add a new subject to the current batch session and synchronize across all students
  void addBatchSubject(String subjectName, double maxMarks) {
    final cleanName = subjectName.trim();
    if (cleanName.isEmpty) return;
    final validMax = maxMarks > 0 ? maxMarks : 100.0;

    _batchSubjects.add(BatchSubjectConfig(name: cleanName, maxMarks: validMax));

    final formattedMax = validMax.toInt() == validMax ? validMax.toInt().toString() : validMax.toString();

    for (var bEntry in _batchMarksheetEntries) {
      final subCtrl = TextEditingController(text: cleanName);
      final marksCtrl = TextEditingController();
      final maxCtrl = TextEditingController(text: formattedMax);

      bEntry.subjectEntries.add(
        ExternalSubjectEntry(
          subjectController: subCtrl,
          marksController: marksCtrl,
          maxMarksController: maxCtrl,
          marksObtained: 0.0,
          maxMarks: validMax,
          grade: 'E',
          percentage: 0.0,
        ),
      );
      bEntry.recalculate();
    }
    notifyListeners();
  }

  /// Update / rename a subject and its max marks, synchronizing across all batch students
  void updateBatchSubject(int index, String newName, double newMaxMarks) {
    if (index < 0 || index >= _batchSubjects.length) return;
    final cleanName = newName.trim();
    if (cleanName.isEmpty) return;
    final validMax = newMaxMarks > 0 ? newMaxMarks : 100.0;

    _batchSubjects[index].name = cleanName;
    _batchSubjects[index].maxMarks = validMax;

    final formattedMax = validMax.toInt() == validMax ? validMax.toInt().toString() : validMax.toString();

    for (var bEntry in _batchMarksheetEntries) {
      if (index < bEntry.subjectEntries.length) {
        final sub = bEntry.subjectEntries[index];
        sub.subjectController.text = cleanName;
        sub.maxMarks = validMax;
        sub.maxMarksController.text = formattedMax;

        if (sub.marksObtained > validMax) {
          sub.errorText = '> ${validMax.toInt()}';
        } else {
          sub.errorText = null;
        }

        if (validMax > 0) {
          sub.percentage = (sub.marksObtained / validMax) * 100.0;
          sub.grade = MarkModel.calculateGrade(sub.marksObtained, validMax);
        }
        bEntry.recalculate();
      }
    }
    notifyListeners();
  }

  /// Remove a subject at index from the batch and all student marksheets
  void removeBatchSubject(int index) {
    if (index < 0 || index >= _batchSubjects.length) return;

    _batchSubjects.removeAt(index);

    for (var bEntry in _batchMarksheetEntries) {
      if (index < bEntry.subjectEntries.length) {
        final removed = bEntry.subjectEntries.removeAt(index);
        removed.dispose();
        bEntry.recalculate();
      }
    }
    notifyListeners();
  }

  /// Reset or load a preset template (e.g. SSLC or Plus Two) into the batch
  void setBatchSubjectsTemplate(List<Map<String, dynamic>> template) {
    _batchSubjects.clear();
    for (final t in template) {
      _batchSubjects.add(BatchSubjectConfig(
        name: t['name'] as String,
        maxMarks: (t['max'] as num).toDouble(),
      ));
    }

    for (var bEntry in _batchMarksheetEntries) {
      for (var s in bEntry.subjectEntries) {
        s.dispose();
      }
      bEntry.subjectEntries.clear();

      for (final bSub in _batchSubjects) {
        final subCtrl = TextEditingController(text: bSub.name);
        final marksCtrl = TextEditingController();
        final maxCtrl = TextEditingController(
          text: bSub.maxMarks.toInt() == bSub.maxMarks ? bSub.maxMarks.toInt().toString() : bSub.maxMarks.toString(),
        );

        bEntry.subjectEntries.add(
          ExternalSubjectEntry(
            subjectController: subCtrl,
            marksController: marksCtrl,
            maxMarksController: maxCtrl,
            marksObtained: 0.0,
            maxMarks: bSub.maxMarks,
            grade: 'E',
            percentage: 0.0,
          ),
        );
      }
      bEntry.recalculate();
    }
    notifyListeners();
  }

  void toggleBatchStudentExpansion(int index) {
    if (index >= 0 && index < _batchMarksheetEntries.length) {
      _batchMarksheetEntries[index].isExpanded = !_batchMarksheetEntries[index].isExpanded;
      notifyListeners();
    }
  }

  void onBatchSubjectMarkChanged(String studentId, int subjectIndex, String value) {
    final entry = _batchMarksheetEntries.firstWhere(
      (e) => e.student.studentId == studentId,
      orElse: () => _batchMarksheetEntries.first,
    );
    if (subjectIndex < 0 || subjectIndex >= entry.subjectEntries.length) return;

    final sub = entry.subjectEntries[subjectIndex];
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      sub.marksObtained = 0.0;
      sub.errorText = null;
      sub.percentage = 0.0;
      sub.grade = 'E';
      entry.recalculate();
      notifyListeners();
      return;
    }

    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      sub.errorText = 'Invalid';
    } else if (parsed < 0) {
      sub.errorText = '< 0';
    } else if (parsed > sub.maxMarks) {
      sub.errorText = '> ${sub.maxMarks.toInt()}';
    } else {
      sub.errorText = null;
      sub.marksObtained = parsed;
    }

    if (sub.maxMarks > 0) {
      sub.percentage = (sub.marksObtained / sub.maxMarks) * 100.0;
      sub.grade = MarkModel.calculateGrade(sub.marksObtained, sub.maxMarks);
    }
    entry.recalculate();
    notifyListeners();
  }

  void onBatchSubjectMaxChanged(String studentId, int subjectIndex, String value) {
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed <= 0) return;

    if (subjectIndex >= 0 && subjectIndex < _batchSubjects.length) {
      _batchSubjects[subjectIndex].maxMarks = parsed;
    }

    final formattedMax = parsed.toInt() == parsed ? parsed.toInt().toString() : parsed.toString();

    // Synchronize across all students in the batch
    for (var bEntry in _batchMarksheetEntries) {
      if (subjectIndex < bEntry.subjectEntries.length) {
        final sub = bEntry.subjectEntries[subjectIndex];
        sub.maxMarks = parsed;
        if (sub.maxMarksController.text != formattedMax) {
          sub.maxMarksController.text = formattedMax;
        }

        if (sub.marksObtained > parsed) {
          sub.errorText = '> ${parsed.toInt()}';
        } else {
          sub.errorText = null;
        }

        sub.percentage = (sub.marksObtained / parsed) * 100.0;
        sub.grade = MarkModel.calculateGrade(sub.marksObtained, parsed);
        bEntry.recalculate();
      }
    }
    notifyListeners();
  }

  /// Batch Save all Multi-Subject Marksheets (Mode A external examination)
  Future<bool> saveBatchMultiSubjectMarksheets({required String updatedBy}) async {
    if (_selectedClass == null && _selectedBatch == null) {
      _sessionErrorMessage = 'No batch or class selected.';
      notifyListeners();
      return false;
    }

    if (_batchMarksheetEntries.isEmpty) {
      _sessionErrorMessage = 'No student marksheets to save.';
      notifyListeners();
      return false;
    }

    final String enteredExam = _examName.trim().isNotEmpty
        ? _examName.trim()
        : _examNameController.text.trim();
    final String examName = enteredExam.isNotEmpty ? enteredExam : 'Examination Result';
    final String effectiveBoard = _boardNameController.text.trim();

    if (examName.isEmpty) {
      _sessionErrorMessage = 'Please specify an examination name.';
      notifyListeners();
      return false;
    }

    // Validate errors
    for (var bEntry in _batchMarksheetEntries) {
      for (var s in bEntry.subjectEntries) {
        if (s.errorText != null) {
          _sessionErrorMessage = 'Please fix mark errors before saving.';
          notifyListeners();
          return false;
        }
      }
    }

    try {
      _isSavingBatchMarksheets = true;
      _sessionErrorMessage = null;
      _sessionSuccessMessage = null;
      notifyListeners();

      final cleanExam = examName.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
      final batchName = _selectedClass?.batchName ?? _selectedBatch?.batchName ?? '';
      final classId = _selectedClass?.classId ?? _selectedBatch?.batchId ?? '';

      final List<MarkModel> marksToSave = [];

      for (var bEntry in _batchMarksheetEntries) {
        final student = bEntry.student;
        final docId = '${student.studentId}_ext_$cleanExam';

        final subjectsList = bEntry.subjectEntries.map((s) => {
          'name': s.subjectController.text.trim(),
          'subject': s.subjectController.text.trim(),
          'marksObtained': s.marksObtained,
          'maxMarks': s.maxMarks,
          'grade': s.grade,
          'percentage': s.percentage,
        }).toList();

        final mark = MarkModel(
          markId: docId,
          studentId: student.studentId,
          studentName: student.name,
          rollNo: student.rollNumber,
          classId: classId,
          section: batchName,
          batch: batchName,
          subject: 'Overall / Multiple',
          examName: examName,
          examinationName: examName,
          examType: examName,
          examDate: _examDate,
          marksObtained: bEntry.totalObtained,
          maxMarks: bEntry.totalMax,
          totalMarks: bEntry.totalObtained,
          totalMaxMarks: bEntry.totalMax,
          overallPercentage: bEntry.percentage,
          grade: bEntry.overallGrade,
          overallGrade: bEntry.overallGrade,
          overallResult: bEntry.overallResult,
          entryMode: 'batch',
          isExternal: true,
          examCategory: 'external',
          boardName: effectiveBoard,
          institutionName: effectiveBoard,
          board: effectiveBoard,
          yearOfPassing: _yearOfPassingController.text.trim(),
          subjects: subjectsList,
          updatedBy: updatedBy,
          updatedAt: DateTime.now(),
        );

        marksToSave.add(mark);
      }

      await _markService.batchSaveMarks(marksToSave);
      _sessionSuccessMessage = 'All ${marksToSave.length} student marksheets saved successfully for "$examName"!';
      return true;
    } catch (e) {
      _sessionErrorMessage = 'Failed to save batch marksheets: $e';
      return false;
    } finally {
      _isSavingBatchMarksheets = false;
      notifyListeners();
    }
  }

  // ==================== ADMIN FILTERING & CRUD ====================
  void setAdminSearchQuery(String query) {
    _adminSearchQuery = query;
    notifyListeners();
  }

  void setAdminFilterClassId(String? classId) {
    _adminFilterClassId = (classId == null || classId == 'All') ? null : classId;
    notifyListeners();
  }

  void setAdminFilterSubject(String? subject) {
    _adminFilterSubject = (subject == null || subject == 'All') ? null : subject;
    notifyListeners();
  }

  void setAdminFilterExamType(String? examType) {
    _adminFilterExamType = (examType == null || examType == 'All') ? null : examType;
    notifyListeners();
  }

  void clearAdminFilters() {
    _adminSearchQuery = '';
    _adminFilterClassId = null;
    _adminFilterBatchId = null;
    _adminFilterSubject = null;
    _adminFilterExamType = null;
    notifyListeners();
  }

  /// Admin filtered marks list
  List<MarkModel> get filteredMarks {
    return _allMarks.where((mark) {
      // Query filter
      if (_adminSearchQuery.isNotEmpty) {
        final q = _adminSearchQuery.toLowerCase();
        final matchesStudent = mark.studentName.toLowerCase().contains(q);
        final matchesRoll = mark.rollNo.toLowerCase().contains(q);
        final matchesSubject = mark.subject.toLowerCase().contains(q);
        final matchesExam = mark.examType.toLowerCase().contains(q);
        if (!matchesStudent && !matchesRoll && !matchesSubject && !matchesExam) {
          return false;
        }
      }

      // Class filter
      if (_adminFilterClassId != null && mark.classId != _adminFilterClassId) {
        return false;
      }

      // Subject filter
      if (_adminFilterSubject != null && mark.subject != _adminFilterSubject) {
        return false;
      }

      // Exam Type filter
      if (_adminFilterExamType != null && mark.examType != _adminFilterExamType) {
        return false;
      }

      return true;
    }).toList()
      ..sort((a, b) {
        if (_adminFilterClassId != null ||
            _adminFilterSubject != null ||
            _adminFilterExamType != null) {
          final rollCmp = StudentModel.compareRollStrings(
            a.rollNo,
            a.studentName,
            b.rollNo,
            b.studentName,
          );
          if (rollCmp != 0) return rollCmp;
        }
        return b.examDate.compareTo(a.examDate);
      });
  }

  /// Admin stats calculation (average score computed strictly from Internal exams)
  Map<String, dynamic> get adminStats {
    final marks = filteredMarks;
    if (marks.isEmpty) {
      return {
        'total': 0,
        'internalCount': 0,
        'averagePercent': 0.0,
        'hasInternalAverage': false,
        'highest': 0.0,
        'lowest': 0.0,
        'grades': <String, int>{'A+': 0, 'A': 0, 'B': 0, 'C': 0, 'D': 0, 'F': 0},
      };
    }

    double highest = marks.first.marksObtained;
    double lowest = marks.first.marksObtained;
    final Map<String, int> grades = {'A+': 0, 'A': 0, 'B': 0, 'C': 0, 'D': 0, 'F': 0};

    for (var m in marks) {
      if (m.marksObtained > highest) highest = m.marksObtained;
      if (m.marksObtained < lowest) lowest = m.marksObtained;

      final g = m.grade.toUpperCase();
      if (grades.containsKey(g)) {
        grades[g] = (grades[g] ?? 0) + 1;
      } else {
        grades['F'] = (grades['F'] ?? 0) + 1;
      }
    }

    final internalMarks = MarkModel.filterInternalMarks(marks);
    final internalAvg = MarkModel.calculateInternalAveragePercent(internalMarks);
    return {
      'total': marks.length,
      'internalCount': internalMarks.length,
      'averagePercent': internalAvg ?? 0.0,
      'hasInternalAverage': internalAvg != null,
      'highest': highest,
      'lowest': lowest,
      'grades': grades,
    };
  }

  /// Admin single mark save or update
  Future<bool> saveOrUpdateMark(MarkModel mark) async {
    try {
      await _markService.saveOrUpdateMark(mark);
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error updating mark: $e');
      }
      return false;
    }
  }

  /// Admin single mark delete
  Future<bool> deleteMark(String markId) async {
    try {
      await _markService.deleteMark(markId);
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error deleting mark: $e');
      }
      return false;
    }
  }

  /// Admin batch delete marks
  Future<bool> deleteMarksBatch(List<String> markIds) async {
    try {
      await _markService.deleteMarksBatch(markIds);
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error batch deleting marks: $e');
      }
      return false;
    }
  }
}
