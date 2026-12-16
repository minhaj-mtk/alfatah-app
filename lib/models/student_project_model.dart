import 'package:cloud_firestore/cloud_firestore.dart';
import 'mark_model.dart';
import 'student_model.dart';

/// Represents a Student Project / Assignment record stored in the
/// `student_projects` Firestore collection.
class StudentProjectModel {
  static const String statusPending = 'Pending';
  static const String statusSubmitted = 'Submitted';
  static const String statusEvaluated = 'Evaluated';

  final String id;
  final String projectGroupId;
  final String projectName;
  final String taskDescription;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String batchId;
  final String batchName;
  final String targetType; // 'batch' | 'student'
  final String assignedDate; // yyyy-MM-dd
  final String dueDate; // yyyy-MM-dd
  final String submittedDate; // yyyy-MM-dd or ''
  final double maxMarks;
  final double? marksObtained;
  final String status; // 'Pending' | 'Submitted' | 'Evaluated'
  final String submissionNote;
  final String remarks;
  final String assignedByUid;
  final String assignedByName;
  final String assignedByRole; // 'admin' | 'teacher'
  final String evaluatedByUid;
  final String evaluatedByName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? evaluatedAt;

  StudentProjectModel({
    required this.id,
    required this.projectGroupId,
    required this.projectName,
    this.taskDescription = '',
    required this.studentId,
    required this.studentName,
    this.rollNumber = '',
    this.batchId = '',
    this.batchName = '',
    this.targetType = 'batch',
    required this.assignedDate,
    required this.dueDate,
    this.submittedDate = '',
    this.maxMarks = 100.0,
    this.marksObtained,
    String status = statusPending,
    this.submissionNote = '',
    this.remarks = '',
    this.assignedByUid = '',
    this.assignedByName = '',
    this.assignedByRole = 'teacher',
    this.evaluatedByUid = '',
    this.evaluatedByName = '',
    DateTime? createdAt,
    DateTime? updatedAt,
    this.evaluatedAt,
  })  : status = normalizeStatus(status),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  static String normalizeStatus(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'submitted':
        return statusSubmitted;
      case 'evaluated':
      case 'graded':
      case 'completed':
        return statusEvaluated;
      case 'pending':
      default:
        return statusPending;
    }
  }

  static String buildDocId(String projectGroupId, String studentId) {
    return '${projectGroupId.trim()}_${studentId.trim()}';
  }

  static String generateGroupId(String projectName) {
    final slug = projectName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final trimmedSlug =
        slug.isEmpty ? 'project' : (slug.length > 24 ? slug.substring(0, 24) : slug);
    return '${trimmedSlug}_${DateTime.now().millisecondsSinceEpoch}';
  }

  static String formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? parseDateKey(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  DateTime? get assignedDateTime => parseDateKey(assignedDate);
  DateTime? get dueDateTime => parseDateKey(dueDate);
  DateTime? get submittedDateTime => parseDateKey(submittedDate);

  bool get isPending => status == statusPending;
  bool get isSubmitted => status == statusSubmitted;
  bool get isEvaluated => status == statusEvaluated;
  bool get isSubmittedOrEvaluated => isSubmitted || isEvaluated;

  bool get isOverdue {
    if (isSubmittedOrEvaluated) return false;
    final due = dueDateTime;
    if (due == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.isAfter(due);
  }

  bool get isDueSoon {
    if (isSubmittedOrEvaluated || isOverdue) return false;
    final due = dueDateTime;
    if (due == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = due.difference(today).inDays;
    return diff >= 0 && diff <= 2;
  }

  double? get percentage {
    if (marksObtained == null || maxMarks <= 0) return null;
    return ((marksObtained! / maxMarks) * 100.0).clamp(0.0, 100.0);
  }

  String get grade {
    if (marksObtained == null || maxMarks <= 0) return '-';
    return MarkModel.calculateGrade(marksObtained!, maxMarks);
  }

  static double? calculateAveragePercent(Iterable<StudentProjectModel> projects) {
    final scored = projects.where((p) => p.percentage != null).toList();
    if (scored.isEmpty) return null;
    final total = scored.fold<double>(0.0, (acc, p) => acc + p.percentage!);
    return (total / scored.length).clamp(0.0, 100.0);
  }

  static int compareByRollThenName(
    StudentProjectModel a,
    StudentProjectModel b,
  ) {
    return StudentModel.compareRollStrings(
      a.rollNumber,
      a.studentName,
      b.rollNumber,
      b.studentName,
    );
  }

  static DateTime? _parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }

  static double _parseDouble(dynamic raw, double fallback) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? fallback;
  }

  static double? _parseNullableDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    final trimmed = raw.toString().trim();
    if (trimmed.isEmpty) return null;
    return double.tryParse(trimmed);
  }

  factory StudentProjectModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return StudentProjectModel.fromMap(data, doc.id);
  }

  factory StudentProjectModel.fromMap(
    Map<String, dynamic> map, [
    String? docId,
  ]) {
    final assignedRaw = (map['assignedDate'] ?? '').toString().trim();
    final createdAt = _parseTimestamp(map['createdAt']) ?? DateTime.now();
    final updatedAt = _parseTimestamp(map['updatedAt']) ?? createdAt;

    return StudentProjectModel(
      id: (docId != null && docId.isNotEmpty)
          ? docId
          : (map['id'] ?? '').toString(),
      projectGroupId: (map['projectGroupId'] ?? docId ?? '').toString(),
      projectName: (map['projectName'] ?? '').toString().trim(),
      taskDescription: (map['taskDescription'] ?? '').toString().trim(),
      studentId: (map['studentId'] ?? '').toString().trim(),
      studentName: (map['studentName'] ?? '').toString().trim(),
      rollNumber: (map['rollNumber'] ?? '').toString().trim(),
      batchId: (map['batchId'] ?? '').toString().trim(),
      batchName: (map['batchName'] ?? '').toString().trim(),
      targetType: (map['targetType'] ?? 'batch').toString().trim(),
      assignedDate:
          assignedRaw.isNotEmpty ? assignedRaw : formatDateKey(createdAt),
      dueDate: (map['dueDate'] ?? '').toString().trim(),
      submittedDate: (map['submittedDate'] ?? '').toString().trim(),
      maxMarks: _parseDouble(map['maxMarks'], 100.0).clamp(1.0, 10000.0),
      marksObtained: _parseNullableDouble(map['marksObtained']),
      status: (map['status'] ?? statusPending).toString(),
      submissionNote: (map['submissionNote'] ?? '').toString().trim(),
      remarks: (map['remarks'] ?? '').toString().trim(),
      assignedByUid: (map['assignedByUid'] ?? '').toString(),
      assignedByName: (map['assignedByName'] ?? '').toString(),
      assignedByRole: (map['assignedByRole'] ?? 'teacher').toString(),
      evaluatedByUid: (map['evaluatedByUid'] ?? '').toString(),
      evaluatedByName: (map['evaluatedByName'] ?? '').toString(),
      createdAt: createdAt,
      updatedAt: updatedAt,
      evaluatedAt: _parseTimestamp(map['evaluatedAt']),
    );
  }

  Map<String, dynamic> toMap({
    bool includeCreatedTimestamp = false,
    bool updateServerTimestamp = true,
  }) {
    return {
      'id': id,
      'projectGroupId': projectGroupId,
      'projectName': projectName,
      'taskDescription': taskDescription,
      'studentId': studentId,
      'studentName': studentName,
      'rollNumber': rollNumber,
      'batchId': batchId,
      'batchName': batchName,
      'targetType': targetType,
      'assignedDate': assignedDate,
      'dueDate': dueDate,
      'submittedDate': submittedDate,
      'maxMarks': maxMarks,
      'marksObtained': marksObtained,
      'status': status,
      'submissionNote': submissionNote,
      'remarks': remarks,
      'assignedByUid': assignedByUid,
      'assignedByName': assignedByName,
      'assignedByRole': assignedByRole,
      'evaluatedByUid': evaluatedByUid,
      'evaluatedByName': evaluatedByName,
      'createdAt': includeCreatedTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt),
      'updatedAt': updateServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt),
      if (evaluatedAt != null) 'evaluatedAt': Timestamp.fromDate(evaluatedAt!),
    };
  }

  StudentProjectModel copyWith({
    String? id,
    String? projectGroupId,
    String? projectName,
    String? taskDescription,
    String? studentId,
    String? studentName,
    String? rollNumber,
    String? batchId,
    String? batchName,
    String? targetType,
    String? assignedDate,
    String? dueDate,
    String? submittedDate,
    double? maxMarks,
    double? marksObtained,
    bool clearMarksObtained = false,
    String? status,
    String? submissionNote,
    String? remarks,
    String? assignedByUid,
    String? assignedByName,
    String? assignedByRole,
    String? evaluatedByUid,
    String? evaluatedByName,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? evaluatedAt,
    bool clearEvaluatedAt = false,
  }) {
    return StudentProjectModel(
      id: id ?? this.id,
      projectGroupId: projectGroupId ?? this.projectGroupId,
      projectName: projectName ?? this.projectName,
      taskDescription: taskDescription ?? this.taskDescription,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      rollNumber: rollNumber ?? this.rollNumber,
      batchId: batchId ?? this.batchId,
      batchName: batchName ?? this.batchName,
      targetType: targetType ?? this.targetType,
      assignedDate: assignedDate ?? this.assignedDate,
      dueDate: dueDate ?? this.dueDate,
      submittedDate: submittedDate ?? this.submittedDate,
      maxMarks: maxMarks ?? this.maxMarks,
      marksObtained:
          clearMarksObtained ? null : (marksObtained ?? this.marksObtained),
      status: status ?? this.status,
      submissionNote: submissionNote ?? this.submissionNote,
      remarks: remarks ?? this.remarks,
      assignedByUid: assignedByUid ?? this.assignedByUid,
      assignedByName: assignedByName ?? this.assignedByName,
      assignedByRole: assignedByRole ?? this.assignedByRole,
      evaluatedByUid: evaluatedByUid ?? this.evaluatedByUid,
      evaluatedByName: evaluatedByName ?? this.evaluatedByName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      evaluatedAt: clearEvaluatedAt ? null : (evaluatedAt ?? this.evaluatedAt),
    );
  }
}
