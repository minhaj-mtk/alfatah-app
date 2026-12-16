import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class StudentModel {
  final String studentId;
  final String registerNumber;
  final String name;
  final String rollNumber;
  final String batchId;
  final String batchName;
  final String place;
  final String phone;
  final String email;
  final String status; // 'active' or 'inactive'
  final DateTime? dob;
  final String photoUrl;
  final DateTime createdAt;

  StudentModel({
    required this.studentId,
    this.registerNumber = '',
    required this.name,
    required this.rollNumber,
    required this.batchId,
    required this.batchName,
    this.place = '',
    this.phone = '',
    this.email = '',
    this.status = 'active',
    this.dob,
    this.photoUrl = '',
    required this.createdAt,
  });

  String get dobFormatted => dob != null ? DateFormat('dd/MM/yyyy').format(dob!) : '';
  String get dobDbString => dob != null ? DateFormat('yyyy-MM-dd').format(dob!) : '';

  /// Parses a student roll number string (e.g. `"#01"`, `" 2 "`, `"10"`)
  /// into an integer for numeric sorting, returning `999999` if missing or non-numeric.
  static int parseNumericRoll(String? rawRoll) {
    final digits = (rawRoll ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 999999;
    return int.tryParse(digits) ?? 999999;
  }

  /// Compares two student entries strictly by numeric Roll Number ascending
  /// (`1, 2, 3, ..., 10`), falling back to alphabetical full name on ties or
  /// missing roll numbers.
  static int compareRollStrings(
    String? rollA,
    String? nameA,
    String? rollB,
    String? nameB,
  ) {
    final aNum = parseNumericRoll(rollA);
    final bNum = parseNumericRoll(rollB);
    if (aNum != bNum) return aNum.compareTo(bNum);
    final aName = (nameA ?? '').trim().toLowerCase();
    final bName = (nameB ?? '').trim().toLowerCase();
    return aName.compareTo(bName);
  }

  /// Comparator sorting `StudentModel` items strictly by numeric Roll Number
  /// ascending (`1, 2, 3, ..., 10`), then alphabetically by student full name.
  static int compareByRollNumber(StudentModel a, StudentModel b) {
    return compareRollStrings(a.rollNumber, a.name, b.rollNumber, b.name);
  }

  static final RegExp _naturalTokenRegex = RegExp(r'\d+|[^\d]+');

  /// Natural / numeric comparison for register/admission numbers such as
  /// `REG-2026-001`, `REG-2026-002`, ..., `REG-2026-015`, ..., `REG-2026-020`.
  ///
  /// Numeric segments are compared numerically (`2 < 15`), while non-numeric
  /// segments are compared case-insensitively with alphabetical string fallback.
  /// Empty register numbers sort after populated ones.
  static int compareRegisterStrings(String? regA, String? regB) {
    final aRaw = (regA ?? '').trim();
    final bRaw = (regB ?? '').trim();
    if (aRaw.isEmpty != bRaw.isEmpty) {
      return aRaw.isEmpty ? 1 : -1;
    }
    if (aRaw.isEmpty && bRaw.isEmpty) return 0;

    final aTokens = _naturalTokenRegex
        .allMatches(aRaw)
        .map((m) => m.group(0)!)
        .toList();
    final bTokens = _naturalTokenRegex
        .allMatches(bRaw)
        .map((m) => m.group(0)!)
        .toList();

    final commonLen =
        aTokens.length < bTokens.length ? aTokens.length : bTokens.length;
    for (var i = 0; i < commonLen; i++) {
      final tA = aTokens[i];
      final tB = bTokens[i];
      final nA = int.tryParse(tA);
      final nB = int.tryParse(tB);
      if (nA != null && nB != null) {
        if (nA != nB) return nA.compareTo(nB);
      } else {
        final cmp = tA.toLowerCase().compareTo(tB.toLowerCase());
        if (cmp != 0) return cmp;
      }
    }

    if (aTokens.length != bTokens.length) {
      return aTokens.length.compareTo(bTokens.length);
    }

    return aRaw.toLowerCase().compareTo(bRaw.toLowerCase());
  }

  /// Comparator sorting `StudentModel` items strictly by natural/numeric
  /// Register / Admission Number ascending, falling back to `compareByRollNumber`.
  static int compareByRegisterNumber(StudentModel a, StudentModel b) {
    final regCmp = compareRegisterStrings(a.registerNumber, b.registerNumber);
    if (regCmp != 0) return regCmp;
    return compareByRollNumber(a, b);
  }

  /// Selects the appropriate Student Roster comparator from [batchFilterId]:
  /// - "All Batches" (`null` or empty) -> Register / Admission Number ascending
  /// - Specific Batch -> numeric Roll Number ascending
  static int Function(StudentModel, StudentModel) rosterComparator({
    String? batchFilterId,
  }) {
    final isAllBatches =
        batchFilterId == null || batchFilterId.trim().isEmpty;
    return isAllBatches ? compareByRegisterNumber : compareByRollNumber;
  }

  factory StudentModel.fromMap(Map<String, dynamic> map, String docId) {
    DateTime? parsedDob;
    final rawDob = map['dob'];
    if (rawDob is Timestamp) {
      parsedDob = rawDob.toDate();
    } else if (rawDob is String && rawDob.isNotEmpty) {
      try {
        parsedDob = DateTime.parse(rawDob);
      } catch (_) {
        try {
          parsedDob = DateFormat('dd/MM/yyyy').parse(rawDob);
        } catch (_) {}
      }
    } else if (map['dobString'] is String && (map['dobString'] as String).isNotEmpty) {
      try {
        parsedDob = DateTime.parse(map['dobString']);
      } catch (_) {}
    }

    return StudentModel(
      studentId: docId,
      registerNumber: map['registerNumber'] ?? map['admissionNo'] ?? '',
      name: map['name'] ?? '',
      rollNumber: map['rollNumber'] ?? '',
      batchId: map['batchId'] ?? '',
      batchName: map['batchName'] ?? '',
      place: map['place'] ?? '',
      phone: map['phone'] ?? '',
      email: map['email'] ?? '',
      status: map['status'] ?? 'active',
      dob: parsedDob,
      photoUrl: map['photoUrl'] ?? map['photoURL'] ?? map['avatarUrl'] ?? map['avatarURL'] ?? '',
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'studentId': studentId,
      'registerNumber': registerNumber,
      'admissionNo': registerNumber,
      'name': name,
      'rollNumber': rollNumber,
      'batchId': batchId,
      'batchName': batchName,
      'place': place,
      'phone': phone,
      'email': email,
      'status': status,
      'dob': dob != null ? Timestamp.fromDate(dob!) : null,
      'dobString': dob != null ? DateFormat('yyyy-MM-dd').format(dob!) : '',
      'photoUrl': photoUrl,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  StudentModel copyWith({
    String? registerNumber,
    String? name,
    String? rollNumber,
    String? batchId,
    String? batchName,
    String? place,
    String? phone,
    String? email,
    String? status,
    DateTime? dob,
    String? photoUrl,
  }) {
    return StudentModel(
      studentId: studentId,
      registerNumber: registerNumber ?? this.registerNumber,
      name: name ?? this.name,
      rollNumber: rollNumber ?? this.rollNumber,
      batchId: batchId ?? this.batchId,
      batchName: batchName ?? this.batchName,
      place: place ?? this.place,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      status: status ?? this.status,
      dob: dob ?? this.dob,
      photoUrl: photoUrl ?? this.photoUrl,
      createdAt: createdAt,
    );
  }
}

/// Minimal public autocomplete entry from `student_lookup`.
/// Strictly excludes DOB, roll number, admission number, phone, and email.
class StudentLookupEntry {
  final String studentId;
  final String name;
  final String batchName;
  final String place;

  const StudentLookupEntry({
    required this.studentId,
    required this.name,
    required this.batchName,
    required this.place,
  });

  factory StudentLookupEntry.fromMap(Map<String, dynamic> map, String docId) {
    return StudentLookupEntry(
      studentId: docId,
      name: (map['name'] ?? '').toString().trim(),
      batchName: (map['batchName'] ?? '').toString().trim(),
      place: (map['place'] ?? '').toString().trim(),
    );
  }

  /// Displays "Batch • Place", or just whichever field is non-empty.
  String get secondarySubtitle {
    if (batchName.isNotEmpty && place.isNotEmpty) {
      return '$batchName • $place';
    }
    if (batchName.isNotEmpty) return batchName;
    return place;
  }
}
