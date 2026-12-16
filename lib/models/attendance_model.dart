import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceModel {
  final String attendanceId;
  final String classId;
  final String className;
  final String subjectName;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String batchId;
  final String batchNumber;
  final String teacherId;
  final String date; // YYYY-MM-DD
  final String startTime;
  final String endTime;
  final String status; // 'present', 'absent', 'late', 'medical'
  final String remarks;
  final DateTime markedAt;

  AttendanceModel({
    required this.attendanceId,
    required this.classId,
    this.className = '',
    this.subjectName = '',
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.batchId,
    required this.batchNumber,
    required this.teacherId,
    required this.date,
    this.startTime = '',
    this.endTime = '',
    required this.status,
    this.remarks = '',
    required this.markedAt,
  });

  bool get isPresent => status.trim().toLowerCase() == 'present';
  bool get isLate => status.trim().toLowerCase() == 'late';
  bool get isMedical => status.trim().toLowerCase() == 'medical';
  bool get isAbsent => status.trim().toLowerCase() == 'absent';

  factory AttendanceModel.fromMap(Map<String, dynamic> map, String docId) {
    return AttendanceModel(
      attendanceId: docId,
      classId: map['classId'] ?? '',
      className: map['className'] ?? '',
      subjectName: map['subjectName'] ?? map['subject'] ?? '',
      studentId: map['studentId'] ?? '',
      studentName: map['studentName'] ?? '',
      rollNumber: map['rollNumber'] ?? '',
      batchId: map['batchId'] ?? '',
      batchNumber: map['batchNumber'] ?? '',
      teacherId: map['teacherId'] ?? '',
      date: map['date'] ?? '',
      startTime: map['startTime'] ?? '',
      endTime: map['endTime'] ?? '',
      status: (map['status'] ?? 'absent').toString().trim().toLowerCase(),
      remarks: (map['remarks'] ?? '').toString().trim(),
      markedAt: map['markedAt'] != null
          ? (map['markedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'attendanceId': attendanceId,
      'classId': classId,
      if (className.isNotEmpty) 'className': className,
      if (subjectName.isNotEmpty) 'subjectName': subjectName,
      'studentId': studentId,
      'studentName': studentName,
      'rollNumber': rollNumber,
      'batchId': batchId,
      'batchNumber': batchNumber,
      'teacherId': teacherId,
      'date': date,
      'startTime': startTime,
      'endTime': endTime,
      'status': status,
      'remarks': remarks,
      'markedAt': Timestamp.fromDate(markedAt),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  AttendanceModel copyWith({
    String? attendanceId,
    String? date,
    String? startTime,
    String? endTime,
    String? status,
    String? remarks,
    DateTime? markedAt,
  }) {
    return AttendanceModel(
      attendanceId: attendanceId ?? this.attendanceId,
      classId: classId,
      className: className,
      subjectName: subjectName,
      studentId: studentId,
      studentName: studentName,
      rollNumber: rollNumber,
      batchId: batchId,
      batchNumber: batchNumber,
      teacherId: teacherId,
      date: date ?? this.date,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      status: status ?? this.status,
      remarks: remarks ?? this.remarks,
      markedAt: markedAt ?? this.markedAt,
    );
  }
}
