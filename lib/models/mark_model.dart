import 'package:cloud_firestore/cloud_firestore.dart';

class MarkModel {
  final String markId;
  final String studentId;
  final String studentName;
  final String rollNo;
  final String classId;
  final String section;
  final String batch;
  final String subject;
  final String examName;
  final String examType;
  final DateTime examDate;
  final double marksObtained;
  final double maxMarks;
  final String grade;
  final String entryMode;
  final String remarks;
  final bool isExternal;
  final String examCategory;
  final String boardName;
  final String institutionName;
  final String yearOfPassing;
  final List<Map<String, dynamic>> subjects;
  final double totalMarks;
  final double totalMaxMarks;
  final double overallPercentage;
  final String overallGrade;
  final String overallResult;
  final String updatedBy;
  final DateTime updatedAt;

  MarkModel({
    required this.markId,
    required this.studentId,
    required this.studentName,
    required this.rollNo,
    required this.classId,
    this.section = '',
    this.batch = '',
    required this.subject,
    String? examName,
    String? examinationName,
    this.examType = '',
    DateTime? examDate,
    required this.marksObtained,
    required this.maxMarks,
    required this.grade,
    this.entryMode = 'batch',
    this.remarks = '',
    this.isExternal = false,
    this.examCategory = 'internal',
    String? boardName,
    String? institutionName,
    String? board,
    this.yearOfPassing = '',
    List<Map<String, dynamic>>? subjects,
    double? totalMarks,
    double? totalMaxMarks,
    double? overallPercentage,
    String? overallGrade,
    this.overallResult = '',
    required this.updatedBy,
    required this.updatedAt,
  })  : examName = (examName != null && examName.trim().isNotEmpty)
            ? examName.trim()
            : ((examinationName != null && examinationName.trim().isNotEmpty)
                ? examinationName.trim()
                : (examType.trim().isNotEmpty ? examType.trim() : 'Examination Result')),
        boardName = (boardName != null && boardName.trim().isNotEmpty)
            ? boardName.trim()
            : ((institutionName != null && institutionName.trim().isNotEmpty)
                ? institutionName.trim()
                : (board?.trim() ?? '')),
        institutionName = (institutionName != null && institutionName.trim().isNotEmpty)
            ? institutionName.trim()
            : ((boardName != null && boardName.trim().isNotEmpty)
                ? boardName.trim()
                : (board?.trim() ?? '')),
        subjects = subjects ?? const [],
        totalMarks = totalMarks ?? marksObtained,
        totalMaxMarks = totalMaxMarks ?? maxMarks,
        overallPercentage = overallPercentage ??
            (maxMarks > 0 ? (marksObtained / maxMarks) * 100.0 : 0.0),
        overallGrade = overallGrade ?? grade,
        examDate = examDate ?? updatedAt;

  String get board => boardName;
  String get examinationName => examName;

  /// Deterministic ID generator for deduplication
  static String generateMarkId({
    required String classId,
    required String studentId,
    required String subject,
    required String examType,
  }) {
    final cleanSubject = subject.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
    final cleanExam = examType.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
    return '${classId}_${studentId}_${cleanSubject}_$cleanExam';
  }

  /// Returns `true` when this mark belongs to an Internal / Institutional exam
  /// and `false` for External / Board / Previous Academic qualification records.
  bool get isInternalExam {
    if (isExternal) return false;
    final cat = examCategory.trim().toLowerCase();
    if (cat.contains('external') ||
        cat.contains('board') ||
        cat.contains('previous') ||
        cat.contains('sslc') ||
        cat.contains('plus two') ||
        cat.contains('entrance') ||
        cat.contains('transfer')) {
      return false;
    }
    return true;
  }

  /// Percentage getter
  double get percentage {
    if (maxMarks <= 0) return 0.0;
    return (marksObtained / maxMarks) * 100.0;
  }

  /// Effective percentage across single-subject or stored overall values.
  double get effectivePercentage {
    if (maxMarks > 0) return (marksObtained / maxMarks) * 100.0;
    return overallPercentage;
  }

  /// Filters [marks] to include only Internal / Institutional exam results.
  static List<MarkModel> filterInternalMarks(Iterable<MarkModel> marks) {
    return marks.where((m) => m.isInternalExam).toList();
  }

  /// Calculates average percentage strictly from Internal exam entries.
  /// Returns `null` when no internal exam results exist.
  static double? calculateInternalAveragePercent(Iterable<MarkModel> marks) {
    final internal = filterInternalMarks(marks);
    if (internal.isEmpty) return null;
    double totalPct = 0.0;
    for (final m in internal) {
      totalPct += m.effectivePercentage;
    }
    return totalPct / internal.length;
  }

  /// Auto-calculate grade based on standard 9-point / SSLC grading system
  static String calculateGrade(double marksObtained, double maxMarks) {
    if (maxMarks <= 0) return 'N/A';
    final percent = (marksObtained / maxMarks) * 100.0;

    if (percent >= 90.0) return 'A+';
    if (percent >= 80.0) return 'A';
    if (percent >= 70.0) return 'B+';
    if (percent >= 60.0) return 'B';
    if (percent >= 50.0) return 'C+';
    if (percent >= 40.0) return 'C';
    if (percent >= 30.0) return 'D+';
    return 'E';
  }

  /// Compute overall qualification result based on all subject scores
  static String calculateOverallResult(List<Map<String, dynamic>> subjects) {
    if (subjects.isEmpty) return 'Passed';
    bool allPassed = true;
    for (final s in subjects) {
      final grade = (s['grade']?.toString() ?? '').toUpperCase();
      if (grade == 'E' || grade == 'F') {
        allPassed = false;
        break;
      }
      final marks = (s['marksObtained'] is num)
          ? (s['marksObtained'] as num).toDouble()
          : (double.tryParse(s['marksObtained']?.toString() ?? '0') ?? 0.0);
      final max = (s['maxMarks'] is num)
          ? (s['maxMarks'] as num).toDouble()
          : (double.tryParse(s['maxMarks']?.toString() ?? '100') ?? 100.0);
      if (max > 0 && (marks / max) < 0.3) {
        allPassed = false;
        break;
      }
    }
    return allPassed ? 'Passed' : 'Needs Improvement';
  }

  /// Construct MarkModel from Firestore DocumentSnapshot
  factory MarkModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return MarkModel.fromMap(data, doc.id);
  }

  /// Construct MarkModel from generic Map
  factory MarkModel.fromMap(Map<String, dynamic> map, [String? docId]) {
    final double marks = (map['marksObtained'] is num)
        ? (map['marksObtained'] as num).toDouble()
        : double.tryParse(map['marksObtained']?.toString() ?? '0') ?? 0.0;

    final double max = (map['maxMarks'] is num)
        ? (map['maxMarks'] as num).toDouble()
        : double.tryParse(map['maxMarks']?.toString() ?? '100') ?? 100.0;

    final String calcGrade = map['grade']?.toString().isNotEmpty == true
        ? map['grade'].toString()
        : calculateGrade(marks, max);

    DateTime parsedUpdatedAt;
    if (map['updatedAt'] is Timestamp) {
      parsedUpdatedAt = (map['updatedAt'] as Timestamp).toDate();
    } else if (map['updatedAt'] is String) {
      parsedUpdatedAt = DateTime.tryParse(map['updatedAt']) ?? DateTime.now();
    } else {
      parsedUpdatedAt = DateTime.now();
    }

    DateTime parsedExamDate;
    if (map['examDate'] is Timestamp) {
      parsedExamDate = (map['examDate'] as Timestamp).toDate();
    } else if (map['examDate'] is String) {
      parsedExamDate = DateTime.tryParse(map['examDate']) ?? parsedUpdatedAt;
    } else {
      parsedExamDate = parsedUpdatedAt;
    }

    final String eName = (map['examName']?.toString().trim().isNotEmpty == true)
        ? map['examName'].toString().trim()
        : ((map['examinationName']?.toString().trim().isNotEmpty == true)
            ? map['examinationName'].toString().trim()
            : ((map['examType']?.toString().trim().isNotEmpty == true)
                ? map['examType'].toString().trim()
                : (map['exam']?.toString().trim() ?? 'Examination Result')));

    final String eType = (map['examType']?.toString().trim().isNotEmpty == true)
        ? map['examType'].toString().trim()
        : eName;

    final String bName = (map['boardName']?.toString().trim().isNotEmpty == true)
        ? map['boardName'].toString().trim()
        : ((map['institutionName']?.toString().trim().isNotEmpty == true)
            ? map['institutionName'].toString().trim()
            : ((map['board']?.toString().trim().isNotEmpty == true)
                ? map['board'].toString().trim()
                : (map['institution']?.toString().trim() ?? '')));

    final String bBatch = map['batch']?.toString().isNotEmpty == true
        ? map['batch'].toString()
        : (map['section']?.toString() ?? '');
    final String sName = map['section']?.toString().isNotEmpty == true
        ? map['section'].toString()
        : bBatch;

    List<Map<String, dynamic>> parsedSubjects = [];
    if (map['subjects'] is List) {
      parsedSubjects = (map['subjects'] as List).map((s) {
        if (s is Map) {
          final subMap = Map<String, dynamic>.from(s);
          final name = subMap['name']?.toString() ?? (subMap['subject']?.toString() ?? '');
          subMap['name'] = name;
          subMap['subject'] = name;
          return subMap;
        }
        return <String, dynamic>{};
      }).toList();
    }

    final double tMarks = (map['totalMarks'] is num)
        ? (map['totalMarks'] as num).toDouble()
        : marks;
    final double tMax = (map['totalMaxMarks'] is num)
        ? (map['totalMaxMarks'] as num).toDouble()
        : max;
    final double oPercent = (map['overallPercentage'] is num)
        ? (map['overallPercentage'] as num).toDouble()
        : (tMax > 0 ? (tMarks / tMax) * 100.0 : 0.0);
    final String oGrade = map['overallGrade']?.toString().isNotEmpty == true
        ? map['overallGrade'].toString()
        : calcGrade;
    final String oResult = map['overallResult']?.toString().isNotEmpty == true
        ? map['overallResult'].toString()
        : calculateOverallResult(parsedSubjects);

    final rawCategory = map['examCategory']?.toString().trim() ?? '';
    final rawCategoryLower = rawCategory.toLowerCase();
    final parsedIsExternal = map['isExternal'] == true ||
        rawCategoryLower.contains('external') ||
        rawCategoryLower.contains('board') ||
        rawCategoryLower.contains('previous');

    return MarkModel(
      markId: docId ?? map['markId'] ?? '',
      studentId: map['studentId']?.toString() ?? '',
      studentName: map['studentName']?.toString() ?? '',
      rollNo: map['rollNo']?.toString() ?? '',
      classId: map['classId']?.toString() ?? '',
      section: sName,
      batch: bBatch,
      subject: map['subject']?.toString() ?? '',
      examName: eName,
      examinationName: eName,
      examType: eType,
      examDate: parsedExamDate,
      marksObtained: marks,
      maxMarks: max,
      grade: calcGrade,
      entryMode: map['entryMode']?.toString() ?? 'batch',
      remarks: map['remarks']?.toString() ?? '',
      isExternal: parsedIsExternal,
      examCategory: rawCategory.isNotEmpty
          ? rawCategory
          : (parsedIsExternal ? 'external' : 'internal'),
      boardName: bName,
      institutionName: bName,
      board: bName,
      yearOfPassing: map['yearOfPassing']?.toString() ?? '',
      subjects: parsedSubjects,
      totalMarks: tMarks,
      totalMaxMarks: tMax,
      overallPercentage: oPercent,
      overallGrade: oGrade,
      overallResult: oResult,
      updatedBy: map['updatedBy']?.toString() ?? '',
      updatedAt: parsedUpdatedAt,
    );
  }

  /// Convert to Firestore Map representation
  Map<String, dynamic> toFirestore() {
    final normalizedSubjects = subjects.map((s) {
      final name = s['name']?.toString() ?? (s['subject']?.toString() ?? '');
      return {
        'name': name,
        'subject': name,
        'marksObtained': s['marksObtained'],
        'maxMarks': s['maxMarks'],
        'grade': s['grade'],
        'percentage': s['percentage'],
      };
    }).toList();

    final effectiveExamName = examName.trim().isNotEmpty
        ? examName.trim()
        : (examType.trim().isNotEmpty ? examType.trim() : 'Examination Result');

    final effectiveBoard = boardName.trim().isNotEmpty
        ? boardName.trim()
        : institutionName.trim();

    return {
      'markId': markId,
      'studentId': studentId,
      'studentName': studentName,
      'rollNo': rollNo,
      'classId': classId,
      'section': section.isNotEmpty ? section : batch,
      'batch': batch.isNotEmpty ? batch : section,
      'subject': subject,
      'examName': effectiveExamName,
      'examinationName': effectiveExamName,
      'examType': examType.isNotEmpty ? examType : effectiveExamName,
      'examDate': Timestamp.fromDate(examDate),
      'marksObtained': marksObtained,
      'maxMarks': maxMarks,
      'grade': grade.isNotEmpty ? grade : calculateGrade(marksObtained, maxMarks),
      'entryMode': entryMode,
      'remarks': remarks,
      'isExternal': isExternal,
      'examCategory': examCategory,
      'boardName': effectiveBoard,
      'institutionName': effectiveBoard,
      'board': effectiveBoard,
      'yearOfPassing': yearOfPassing,
      'totalMarks': totalMarks,
      'totalMaxMarks': totalMaxMarks,
      'overallPercentage': overallPercentage,
      'overallGrade': overallGrade,
      'overallResult': overallResult.isNotEmpty ? overallResult : calculateOverallResult(subjects),
      'subjects': normalizedSubjects,
      'updatedBy': updatedBy,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Map for local serialization/debugging
  Map<String, dynamic> toMap() {
    final effectiveExamName = examName.trim().isNotEmpty
        ? examName.trim()
        : (examType.trim().isNotEmpty ? examType.trim() : 'Examination Result');

    final effectiveBoard = boardName.trim().isNotEmpty
        ? boardName.trim()
        : institutionName.trim();

    return {
      'markId': markId,
      'studentId': studentId,
      'studentName': studentName,
      'rollNo': rollNo,
      'classId': classId,
      'section': section,
      'batch': batch,
      'subject': subject,
      'examName': effectiveExamName,
      'examinationName': effectiveExamName,
      'examType': examType,
      'examDate': Timestamp.fromDate(examDate),
      'marksObtained': marksObtained,
      'maxMarks': maxMarks,
      'grade': grade,
      'entryMode': entryMode,
      'remarks': remarks,
      'isExternal': isExternal,
      'examCategory': examCategory,
      'boardName': effectiveBoard,
      'institutionName': effectiveBoard,
      'board': effectiveBoard,
      'yearOfPassing': yearOfPassing,
      'totalMarks': totalMarks,
      'totalMaxMarks': totalMaxMarks,
      'overallPercentage': overallPercentage,
      'overallGrade': overallGrade,
      'overallResult': overallResult,
      'subjects': subjects,
      'updatedBy': updatedBy,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  MarkModel copyWith({
    String? markId,
    String? studentId,
    String? studentName,
    String? rollNo,
    String? classId,
    String? section,
    String? batch,
    String? subject,
    String? examName,
    String? examinationName,
    String? examType,
    DateTime? examDate,
    double? marksObtained,
    double? maxMarks,
    String? grade,
    String? entryMode,
    String? remarks,
    bool? isExternal,
    String? examCategory,
    String? boardName,
    String? institutionName,
    String? board,
    String? yearOfPassing,
    List<Map<String, dynamic>>? subjects,
    double? totalMarks,
    double? totalMaxMarks,
    double? overallPercentage,
    String? overallGrade,
    String? overallResult,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    final double updatedMarks = marksObtained ?? this.marksObtained;
    final double updatedMax = maxMarks ?? this.maxMarks;
    final String updatedGrade = grade ?? calculateGrade(updatedMarks, updatedMax);

    final resolvedBoard = (boardName != null && boardName.isNotEmpty)
        ? boardName
        : ((institutionName != null && institutionName.isNotEmpty)
            ? institutionName
            : (board ?? this.boardName));

    final resolvedExam = (examName != null && examName.isNotEmpty)
        ? examName
        : (examinationName ?? this.examName);

    return MarkModel(
      markId: markId ?? this.markId,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      rollNo: rollNo ?? this.rollNo,
      classId: classId ?? this.classId,
      section: section ?? this.section,
      batch: batch ?? this.batch,
      subject: subject ?? this.subject,
      examName: resolvedExam,
      examinationName: resolvedExam,
      examType: examType ?? this.examType,
      examDate: examDate ?? this.examDate,
      marksObtained: updatedMarks,
      maxMarks: updatedMax,
      grade: updatedGrade,
      entryMode: entryMode ?? this.entryMode,
      remarks: remarks ?? this.remarks,
      isExternal: isExternal ?? this.isExternal,
      examCategory: examCategory ?? this.examCategory,
      boardName: resolvedBoard,
      institutionName: resolvedBoard,
      board: resolvedBoard,
      yearOfPassing: yearOfPassing ?? this.yearOfPassing,
      subjects: subjects ?? this.subjects,
      totalMarks: totalMarks ?? this.totalMarks,
      totalMaxMarks: totalMaxMarks ?? this.totalMaxMarks,
      overallPercentage: overallPercentage ?? this.overallPercentage,
      overallGrade: overallGrade ?? this.overallGrade,
      overallResult: overallResult ?? this.overallResult,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
