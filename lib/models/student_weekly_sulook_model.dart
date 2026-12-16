import 'package:cloud_firestore/cloud_firestore.dart';
import 'student_daily_report_model.dart';

/// Model representing a student's Weekly Sulook evaluation (out of 100)
/// stored in the `student_weekly_sulook` Firestore collection.
class StudentWeeklySulookModel {
  final String id;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String batchId;
  final String batchName;
  final String weekEndDate; // YYYY-MM-DD (Canonical week-ending date)
  final String weekLabel;
  final double sulookScore;
  final String remarks;
  final String recordedByUid;
  final String recordedByName;
  final String recordedByRole;
  final DateTime createdAt;
  final DateTime updatedAt;

  StudentWeeklySulookModel({
    required this.id,
    required this.studentId,
    required this.studentName,
    this.rollNumber = '',
    this.batchId = '',
    this.batchName = '',
    required this.weekEndDate,
    this.weekLabel = '',
    required this.sulookScore,
    this.remarks = '',
    this.recordedByUid = '',
    this.recordedByName = '',
    this.recordedByRole = '',
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  /// Deterministic document ID preventing duplicate weekly entries per student per week.
  static String buildDocId(String weekEndDate, String studentId) {
    return '${studentId.trim()}_${weekEndDate.trim()}';
  }

  /// Legacy deterministic document ID format checked during deduplication/edits.
  static String buildLegacyDocId(String weekEndDate, String studentId) {
    return '${weekEndDate.trim()}_${studentId.trim()}';
  }

  factory StudentWeeklySulookModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return StudentWeeklySulookModel.fromMap(data, doc.id);
  }

  factory StudentWeeklySulookModel.fromMap(
    Map<String, dynamic> map,
    String docId,
  ) {
    return StudentWeeklySulookModel(
      id: docId,
      studentId: (map['studentId'] ?? '').toString().trim(),
      studentName: (map['studentName'] ?? '').toString().trim(),
      rollNumber: (map['rollNumber'] ?? '').toString().trim(),
      batchId: (map['batchId'] ?? '').toString().trim(),
      batchName: (map['batchName'] ?? '').toString().trim(),
      weekEndDate: (map['weekEndDate'] ?? '').toString().trim(),
      weekLabel: (map['weekLabel'] ?? '').toString().trim(),
      sulookScore: ReportParseUtils.parseScore(map['sulookScore']),
      remarks: (map['remarks'] ?? '').toString().trim(),
      recordedByUid: (map['recordedByUid'] ?? '').toString().trim(),
      recordedByName: (map['recordedByName'] ?? '').toString().trim(),
      recordedByRole: (map['recordedByRole'] ?? '').toString().trim(),
      createdAt: ReportParseUtils.parseDateTime(map['createdAt']),
      updatedAt: ReportParseUtils.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap({bool forCreation = false}) {
    return {
      'id': id,
      'studentId': studentId,
      'studentName': studentName,
      'rollNumber': rollNumber,
      'batchId': batchId,
      'batchName': batchName,
      'weekEndDate': weekEndDate,
      'weekLabel': weekLabel,
      'sulookScore': sulookScore,
      'remarks': remarks,
      'recordedByUid': recordedByUid,
      'recordedByName': recordedByName,
      'recordedByRole': recordedByRole,
      if (forCreation) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  StudentWeeklySulookModel copyWith({
    String? id,
    String? studentId,
    String? studentName,
    String? rollNumber,
    String? batchId,
    String? batchName,
    String? weekEndDate,
    String? weekLabel,
    double? sulookScore,
    String? remarks,
    String? recordedByUid,
    String? recordedByName,
    String? recordedByRole,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StudentWeeklySulookModel(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      rollNumber: rollNumber ?? this.rollNumber,
      batchId: batchId ?? this.batchId,
      batchName: batchName ?? this.batchName,
      weekEndDate: weekEndDate ?? this.weekEndDate,
      weekLabel: weekLabel ?? this.weekLabel,
      sulookScore: sulookScore ?? this.sulookScore,
      remarks: remarks ?? this.remarks,
      recordedByUid: recordedByUid ?? this.recordedByUid,
      recordedByName: recordedByName ?? this.recordedByName,
      recordedByRole: recordedByRole ?? this.recordedByRole,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
