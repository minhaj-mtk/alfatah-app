import 'package:cloud_firestore/cloud_firestore.dart';

/// Shared parser utilities for Daily Report & Weekly Sulook models.
class ReportParseUtils {
  ReportParseUtils._();

  static DateTime parseDateTime(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null) return parsed;
    }
    return DateTime.now();
  }

  static double parseScore(dynamic raw) {
    if (raw is num) return raw.toDouble().clamp(0.0, 100.0);
    final parsed = double.tryParse(raw?.toString().trim() ?? '');
    if (parsed == null) return 0.0;
    return parsed.clamp(0.0, 100.0);
  }

  static double? parseNullableScore(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble().clamp(0.0, 100.0);
    final trimmed = raw.toString().trim();
    if (trimmed.isEmpty) return null;
    final parsed = double.tryParse(trimmed);
    if (parsed == null) return null;
    return parsed.clamp(0.0, 100.0);
  }

  static String formatScore(double score) {
    if (score.truncateToDouble() == score) {
      return score.toStringAsFixed(0);
    }
    return score.toStringAsFixed(1);
  }
}

/// Logical assessment sections within a Daily Activity Report.
enum DailyReportSection {
  jamath("Jama'th"),
  haddad('Haddad & Thasbeeh'),
  qirath("Qira'th"),
  classPerformance('Class Performance');

  final String label;
  const DailyReportSection(this.label);
}

/// Model representing a single student's Daily Activity & Class Performance Report
/// stored in the `student_daily_reports` Firestore collection.
///
/// Each of the 4 logical sections (`Jama'th`, `Haddad & Thasbeeh`, `Qira'th`,
/// and `Class Performance`) is nullable so partial reports can be submitted and
/// completed later on the same date without treating unrecorded fields as
/// `Absent` or `0`.
class StudentDailyReportModel {
  static const List<String> activityOptions = [
    'Done',
    'Partial',
    'Absent',
    'Medical',
  ];

  final String id;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String batchId;
  final String batchName;
  final String date; // YYYY-MM-DD
  final String? jamath;
  final String? haddadThasbeeh;
  final String? qirath;
  final double? classActive;
  final double? classDiscipline;
  final double? classPreviousLesson;
  final String remarks;
  final String recordedByUid;
  final String recordedByName;
  final String recordedByRole;
  final DateTime createdAt;
  final DateTime updatedAt;

  StudentDailyReportModel({
    required this.id,
    required this.studentId,
    required this.studentName,
    this.rollNumber = '',
    this.batchId = '',
    this.batchName = '',
    required this.date,
    this.jamath,
    this.haddadThasbeeh,
    this.qirath,
    this.classActive,
    this.classDiscipline,
    this.classPreviousLesson,
    this.remarks = '',
    this.recordedByUid = '',
    this.recordedByName = '',
    this.recordedByRole = '',
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  /// Deterministic document ID preventing duplicate entries per student per date.
  static String buildDocId(String date, String studentId) {
    return '${studentId.trim()}_${date.trim()}';
  }

  /// Legacy deterministic document ID format checked during deduplication/edits.
  static String buildLegacyDocId(String date, String studentId) {
    return '${date.trim()}_${studentId.trim()}';
  }

  bool get hasJamath => jamath != null && jamath!.trim().isNotEmpty;
  bool get hasHaddad =>
      haddadThasbeeh != null && haddadThasbeeh!.trim().isNotEmpty;
  bool get hasQirath => qirath != null && qirath!.trim().isNotEmpty;
  bool get hasClassPerformance =>
      classActive != null &&
      classDiscipline != null &&
      classPreviousLesson != null;
  bool get hasAnyClassMarks =>
      classActive != null ||
      classDiscipline != null ||
      classPreviousLesson != null;

  bool hasSectionRecorded(DailyReportSection section) {
    switch (section) {
      case DailyReportSection.jamath:
        return hasJamath;
      case DailyReportSection.haddad:
        return hasHaddad;
      case DailyReportSection.qirath:
        return hasQirath;
      case DailyReportSection.classPerformance:
        return hasClassPerformance;
    }
  }

  List<DailyReportSection> get recordedSections => [
        for (final s in DailyReportSection.values)
          if (hasSectionRecorded(s)) s,
      ];

  List<DailyReportSection> get pendingSections => [
        for (final s in DailyReportSection.values)
          if (!hasSectionRecorded(s)) s,
      ];

  int get completedSectionCount => recordedSections.length;
  int get pendingSectionCount => pendingSections.length;
  bool get isComplete =>
      completedSectionCount == DailyReportSection.values.length;
  bool get isPartial => completedSectionCount > 0 && !isComplete;

  double? get classAverage {
    final scores = <double>[
      if (classActive != null) classActive!,
      if (classDiscipline != null) classDiscipline!,
      if (classPreviousLesson != null) classPreviousLesson!,
    ];
    if (scores.isEmpty) return null;
    return scores.reduce((a, b) => a + b) / scores.length;
  }

  static String? _normalizeNullableOption(dynamic raw) {
    if (raw == null) return null;
    final value = raw.toString().trim();
    if (value.isEmpty) return null;
    for (final opt in activityOptions) {
      if (opt.toLowerCase() == value.toLowerCase()) return opt;
    }
    return null;
  }

  factory StudentDailyReportModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return StudentDailyReportModel.fromMap(data, doc.id);
  }

  factory StudentDailyReportModel.fromMap(
    Map<String, dynamic> map,
    String docId,
  ) {
    return StudentDailyReportModel(
      id: docId,
      studentId: (map['studentId'] ?? '').toString().trim(),
      studentName: (map['studentName'] ?? '').toString().trim(),
      rollNumber: (map['rollNumber'] ?? '').toString().trim(),
      batchId: (map['batchId'] ?? '').toString().trim(),
      batchName: (map['batchName'] ?? '').toString().trim(),
      date: (map['date'] ?? '').toString().trim(),
      jamath: _normalizeNullableOption(map['jamath']),
      haddadThasbeeh: _normalizeNullableOption(map['haddadThasbeeh']),
      qirath: _normalizeNullableOption(map['qirath']),
      classActive: ReportParseUtils.parseNullableScore(map['classActive']),
      classDiscipline:
          ReportParseUtils.parseNullableScore(map['classDiscipline']),
      classPreviousLesson:
          ReportParseUtils.parseNullableScore(map['classPreviousLesson']),
      remarks: (map['remarks'] ?? '').toString().trim(),
      recordedByUid: (map['recordedByUid'] ?? '').toString().trim(),
      recordedByName: (map['recordedByName'] ?? '').toString().trim(),
      recordedByRole: (map['recordedByRole'] ?? '').toString().trim(),
      createdAt: ReportParseUtils.parseDateTime(map['createdAt']),
      updatedAt: ReportParseUtils.parseDateTime(map['updatedAt']),
    );
  }

  /// Combines this existing report with newly entered fields from [incoming]
  /// without overwriting sections that were already recorded here.
  StudentDailyReportModel mergeNewSections(StudentDailyReportModel incoming) {
    final mergedJamath = hasJamath ? jamath : incoming.jamath;
    final mergedHaddad = hasHaddad ? haddadThasbeeh : incoming.haddadThasbeeh;
    final mergedQirath = hasQirath ? qirath : incoming.qirath;
    final mergedActive = classActive ?? incoming.classActive;
    final mergedDisc = classDiscipline ?? incoming.classDiscipline;
    final mergedPrev = classPreviousLesson ?? incoming.classPreviousLesson;

    final existingNote = remarks.trim();
    final incomingNote = incoming.remarks.trim();
    final String mergedRemarks;
    if (existingNote.isEmpty) {
      mergedRemarks = incomingNote;
    } else if (incomingNote.isEmpty || incomingNote == existingNote) {
      mergedRemarks = existingNote;
    } else {
      mergedRemarks = '$existingNote | $incomingNote';
    }

    return copyWith(
      studentName:
          incoming.studentName.isNotEmpty ? incoming.studentName : studentName,
      rollNumber:
          incoming.rollNumber.isNotEmpty ? incoming.rollNumber : rollNumber,
      batchId: incoming.batchId.isNotEmpty ? incoming.batchId : batchId,
      batchName: incoming.batchName.isNotEmpty ? incoming.batchName : batchName,
      jamath: mergedJamath,
      haddadThasbeeh: mergedHaddad,
      qirath: mergedQirath,
      classActive: mergedActive,
      classDiscipline: mergedDisc,
      classPreviousLesson: mergedPrev,
      remarks: mergedRemarks,
      recordedByUid: incoming.recordedByUid.isNotEmpty
          ? incoming.recordedByUid
          : recordedByUid,
      recordedByName: incoming.recordedByName.isNotEmpty
          ? incoming.recordedByName
          : recordedByName,
      recordedByRole: incoming.recordedByRole.isNotEmpty
          ? incoming.recordedByRole
          : recordedByRole,
    );
  }

  Map<String, dynamic> toMap({
    bool forCreation = false,
    bool includeEmptyRemarks = false,
    bool deleteNullSections = false,
  }) {
    final map = <String, dynamic>{
      'id': id,
      'studentId': studentId,
      'studentName': studentName,
      'rollNumber': rollNumber,
      'batchId': batchId,
      'batchName': batchName,
      'date': date,
      'recordedByUid': recordedByUid,
      'recordedByName': recordedByName,
      'recordedByRole': recordedByRole,
      if (forCreation) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    void putOrDelete(String key, dynamic value) {
      if (value != null) {
        map[key] = value;
      } else if (deleteNullSections) {
        map[key] = FieldValue.delete();
      }
    }

    putOrDelete('jamath', jamath);
    putOrDelete('haddadThasbeeh', haddadThasbeeh);
    putOrDelete('qirath', qirath);
    putOrDelete('classActive', classActive);
    putOrDelete('classDiscipline', classDiscipline);
    putOrDelete('classPreviousLesson', classPreviousLesson);
    putOrDelete('classAverage', classAverage);

    if (includeEmptyRemarks || remarks.trim().isNotEmpty) {
      map['remarks'] = remarks.trim();
    }

    return map;
  }

  StudentDailyReportModel copyWith({
    String? id,
    String? studentId,
    String? studentName,
    String? rollNumber,
    String? batchId,
    String? batchName,
    String? date,
    String? jamath,
    String? haddadThasbeeh,
    String? qirath,
    double? classActive,
    double? classDiscipline,
    double? classPreviousLesson,
    String? remarks,
    String? recordedByUid,
    String? recordedByName,
    String? recordedByRole,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StudentDailyReportModel(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      rollNumber: rollNumber ?? this.rollNumber,
      batchId: batchId ?? this.batchId,
      batchName: batchName ?? this.batchName,
      date: date ?? this.date,
      jamath: jamath ?? this.jamath,
      haddadThasbeeh: haddadThasbeeh ?? this.haddadThasbeeh,
      qirath: qirath ?? this.qirath,
      classActive: classActive ?? this.classActive,
      classDiscipline: classDiscipline ?? this.classDiscipline,
      classPreviousLesson: classPreviousLesson ?? this.classPreviousLesson,
      remarks: remarks ?? this.remarks,
      recordedByUid: recordedByUid ?? this.recordedByUid,
      recordedByName: recordedByName ?? this.recordedByName,
      recordedByRole: recordedByRole ?? this.recordedByRole,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
