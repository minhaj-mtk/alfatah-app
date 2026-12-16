import 'package:cloud_firestore/cloud_firestore.dart';

class BatchModel {
  final String batchId;
  final String batchName;
  final String batchNumber;
  final String courseName;
  final String startDate;
  final String endDate;
  final String status; // 'active' or 'completed' / 'inactive'
  final DateTime createdAt;

  BatchModel({
    required this.batchId,
    required this.batchName,
    required this.batchNumber,
    required this.courseName,
    this.startDate = '',
    this.endDate = '',
    this.status = 'active',
    required this.createdAt,
  });

  factory BatchModel.fromMap(Map<String, dynamic> map, String docId) {
    return BatchModel(
      batchId: docId,
      batchName: map['batchName'] ?? '',
      batchNumber: map['batchNumber'] ?? '',
      courseName: map['courseName'] ?? '',
      startDate: map['startDate'] ?? '',
      endDate: map['endDate'] ?? '',
      status: map['status'] ?? 'active',
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'batchId': batchId,
      'batchName': batchName,
      'batchNumber': batchNumber,
      'courseName': courseName,
      'startDate': startDate,
      'endDate': endDate,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  BatchModel copyWith({
    String? batchName,
    String? batchNumber,
    String? courseName,
    String? startDate,
    String? endDate,
    String? status,
  }) {
    return BatchModel(
      batchId: batchId,
      batchName: batchName ?? this.batchName,
      batchNumber: batchNumber ?? this.batchNumber,
      courseName: courseName ?? this.courseName,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }
}
