import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../models/attendance_model.dart';
import '../models/student_model.dart';
import '../models/class_model.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';

class AttendanceProvider extends ChangeNotifier {
  final FirestoreService? _firestoreService;

  // Local transient state for active attendance marking session
  ClassModel? _activeClass;
  List<StudentModel> _classStudents = [];
  Map<String, String> _localAttendanceState = {}; // studentId -> 'present' | 'absent'

  bool _isSaving = false;
  String? _successMessage;
  String? _errorMessage;

  // Stream of all attendance records for Admin reports
  List<AttendanceModel> _allAttendance = [];
  StreamSubscription<User?>? _authSub;
  StreamSubscription? _allAttendanceSub;
  VoidCallback? _unregisterBeforeSignOut;

  ClassModel? get activeClass => _activeClass;
  List<StudentModel> get classStudents => _classStudents;
  Map<String, String> get localAttendanceState => _localAttendanceState;
  bool get isSaving => _isSaving;
  String? get successMessage => _successMessage;
  String? get errorMessage => _errorMessage;
  List<AttendanceModel> get allAttendance => _allAttendance;

  AttendanceProvider({FirestoreService? firestoreService, bool autoListen = true})
      : _firestoreService = firestoreService {
    if (autoListen) {
      _listenToAllAttendance();
    }
  }

  FirestoreService get _service => _firestoreService ?? FirestoreService();

  void _listenToAllAttendance() {
    try {
      _unregisterBeforeSignOut?.call();
      _unregisterBeforeSignOut = AuthService.registerBeforeSignOut(() {
        _syncAttendanceListener(null);
      });
      _syncAttendanceListener(FirebaseAuth.instance.currentUser);
      _authSub?.cancel();
      _authSub = FirebaseAuth.instance.authStateChanges().listen(
        _syncAttendanceListener,
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _syncAttendanceListener(User? user) {
    _allAttendanceSub?.cancel();
    _allAttendanceSub = null;

    if (user == null || user.isAnonymous) {
      if (_allAttendance.isNotEmpty) {
        _allAttendance = [];
        notifyListeners();
      }
      return;
    }

    _allAttendanceSub = _service.getAllAttendanceStream().listen(
      (data) {
        _allAttendance = data;
        notifyListeners();
      },
      onError: (_) {},
    );
  }

  // Initialize marking session for a class with an optional date
  void initializeAttendanceSession(
    ClassModel classModel,
    List<StudentModel> students,
    List<AttendanceModel> existingRecords, {
    DateTime? sessionDate,
    String defaultStatus = 'present',
  }) {
    _activeClass = classModel;
    final sortedStudents = List<StudentModel>.from(students)
      ..sort(StudentModel.compareByRollNumber);
    _classStudents = sortedStudents;
    _localAttendanceState = {};

    final String selectedDate = DateFormat('yyyy-MM-dd').format(sessionDate ?? DateTime.now());

    // Filter existing records for this specific class and date
    final matchingRecords = existingRecords.where((r) {
      return r.classId == classModel.classId && r.date == selectedDate;
    }).toList();

    if (matchingRecords.isNotEmpty) {
      final Map<String, String> existingMap = {
        for (var record in matchingRecords) record.studentId: record.status
      };
      for (var student in sortedStudents) {
        _localAttendanceState[student.studentId] = existingMap[student.studentId] ?? defaultStatus;
      }
    } else {
      for (var student in sortedStudents) {
        _localAttendanceState[student.studentId] = defaultStatus;
      }
    }

    _successMessage = null;
    _errorMessage = null;
    notifyListeners();
  }

  // Dynamic log check & sync when date changes
  void syncSessionForDate({
    required DateTime date,
    required List<AttendanceModel> allRecords,
    String defaultStatus = 'present',
  }) {
    if (_activeClass == null) return;
    final String dateStr = DateFormat('yyyy-MM-dd').format(date);

    final matching = allRecords.where((r) {
      return r.classId == _activeClass!.classId && r.date == dateStr;
    }).toList();

    _localAttendanceState = {};

    if (matching.isNotEmpty) {
      final Map<String, String> existingMap = {
        for (var record in matching) record.studentId: record.status
      };
      for (var student in _classStudents) {
        _localAttendanceState[student.studentId] = existingMap[student.studentId] ?? defaultStatus;
      }
    } else {
      for (var student in _classStudents) {
        _localAttendanceState[student.studentId] = defaultStatus;
      }
    }

    _successMessage = null;
    _errorMessage = null;
    notifyListeners();
  }

  // Toggle student attendance status between 'present' and 'absent'
  void toggleAttendance(String studentId) {
    final current = _localAttendanceState[studentId] ?? 'absent';
    _localAttendanceState[studentId] = (current == 'present') ? 'absent' : 'present';
    notifyListeners();
  }

  // Mark all students Present or Absent
  void setAllAttendance(String status) {
    for (var student in _classStudents) {
      _localAttendanceState[student.studentId] = status;
    }
    notifyListeners();
  }

  // Save attendance batch write to Firestore using explicit session date & time
  Future<bool> saveAttendance({
    required String teacherId,
    DateTime? sessionDate,
    TimeOfDay? sessionTime,
    String? formattedStartTime,
    String? formattedEndTime,
  }) async {
    if (_activeClass == null) return false;

    try {
      _isSaving = true;
      _errorMessage = null;
      _successMessage = null;
      notifyListeners();

      final dateToUse = sessionDate ?? DateTime.now();
      final timeToUse = sessionTime ?? TimeOfDay.now();

      final DateTime submissionDateTime = DateTime(
        dateToUse.year,
        dateToUse.month,
        dateToUse.day,
        timeToUse.hour,
        timeToUse.minute,
      );

      final String recordDate = DateFormat('yyyy-MM-dd').format(dateToUse);
      final String startTimeStr = formattedStartTime ??
          (sessionTime != null
              ? DateFormat('h:mm a').format(submissionDateTime)
              : (_activeClass!.startTime.isNotEmpty ? _activeClass!.startTime : DateFormat('h:mm a').format(submissionDateTime)));
      final String endTimeStr = formattedEndTime ?? (_activeClass!.endTime.isNotEmpty ? _activeClass!.endTime : '');

      final List<AttendanceModel> records = _classStudents.map((student) {
        final status = _localAttendanceState[student.studentId] ?? 'present';
        return AttendanceModel(
          attendanceId: '${_activeClass!.classId}_${student.studentId}_$recordDate',
          classId: _activeClass!.classId,
          className: _activeClass!.className,
          subjectName: _activeClass!.subject,
          studentId: student.studentId,
          studentName: student.name,
          rollNumber: student.rollNumber,
          batchId: _activeClass!.batchId,
          batchNumber: _activeClass!.batchNumber,
          teacherId: teacherId,
          date: recordDate,
          startTime: startTimeStr,
          endTime: endTimeStr,
          status: status,
          markedAt: submissionDateTime,
        );
      }).toList();

      await _service.saveBatchAttendance(records);

      _isSaving = false;
      _successMessage = 'Attendance saved successfully for $recordDate.';
      notifyListeners();
      return true;
    } catch (e) {
      _isSaving = false;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  // Stats calculation helper for a list of records
  Map<String, dynamic> calculateAttendanceStats(List<AttendanceModel> records) {
    final total = records.length;
    final present = records.where((r) => r.isPresent).length;
    final absent = total - present;
    final percentage = total > 0 ? (present / total * 100).toStringAsFixed(1) : '0.0';

    return {
      'total': total,
      'present': present,
      'absent': absent,
      'percentage': percentage,
    };
  }

  // Calculate attendance percentage for assigned classes of a logged-in teacher dynamically from Firebase records
  String getTeacherAttendancePercentage(List<String> assignedClassIds, String teacherId) {
    final teacherRecords = _allAttendance.where((record) {
      return (teacherId.isNotEmpty && record.teacherId == teacherId) ||
          assignedClassIds.contains(record.classId);
    }).toList();

    if (teacherRecords.isEmpty) {
      return '0%';
    }

    final total = teacherRecords.length;
    final present = teacherRecords.where((r) => r.isPresent).length;
    final percentage = (present / total) * 100;

    if (percentage % 1 == 0) {
      return '${percentage.toInt()}%';
    } else {
      return '${percentage.toStringAsFixed(1)}%';
    }
  }

  void clearMessages() {
    _successMessage = null;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _unregisterBeforeSignOut?.call();
    _authSub?.cancel();
    _allAttendanceSub?.cancel();
    super.dispose();
  }
}
