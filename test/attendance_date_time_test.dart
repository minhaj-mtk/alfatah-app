import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:academic_management_system/models/attendance_model.dart';
import 'package:academic_management_system/models/class_model.dart';
import 'package:academic_management_system/models/student_model.dart';
import 'package:academic_management_system/providers/attendance_provider.dart';

void main() {
  group('Attendance Date & Time Tests', () {
    test('AttendanceModel toMap handles custom submission DateTime', () {
      final testDate = DateTime(2026, 9, 25, 10, 30);
      final model = AttendanceModel(
        attendanceId: 'c1_s1_2026-09-25',
        classId: 'c1',
        className: 'Physics 101',
        subjectName: 'Physics',
        studentId: 's1',
        studentName: 'Alice',
        rollNumber: 'P01',
        batchId: 'b1',
        batchNumber: '1',
        teacherId: 't1',
        date: '2026-09-25',
        startTime: '10:30 AM',
        endTime: '12:00 PM',
        status: 'present',
        markedAt: testDate,
      );

      final map = model.toMap();
      expect(map['date'], '2026-09-25');
      expect(map['status'], 'present');
      expect((map['markedAt'] as Timestamp).toDate(), testDate);
      expect(map.containsKey('updatedAt'), isTrue);
    });

    test('AttendanceProvider syncSessionForDate loads existing logs correctly', () {
      final provider = AttendanceProvider(autoListen: false);
      final testClass = ClassModel(
        classId: 'class_math',
        className: 'Calculus',
        subject: 'Math',
        batchId: 'batch_1',
        batchName: 'Batch A',
        batchNumber: 'Batch 1',
        teacherId: 'teacher_1',
        teacherName: 'Prof. John',
        room: 'Room 101',
        startTime: '09:00 AM',
        endTime: '10:30 AM',
        date: '2026-09-20',
        createdAt: DateTime.now(),
      );

      final student1 = StudentModel(
        studentId: 'student_1',
        name: 'Student One',
        email: 's1@test.com',
        phone: '1234567890',
        rollNumber: 'R01',
        batchId: 'batch_1',
        batchName: 'Batch A',
        createdAt: DateTime.now(),
      );

      final student2 = StudentModel(
        studentId: 'student_2',
        name: 'Student Two',
        email: 's2@test.com',
        phone: '1234567891',
        rollNumber: 'R02',
        batchId: 'batch_1',
        batchName: 'Batch A',
        createdAt: DateTime.now(),
      );

      final pastDate = DateTime(2026, 9, 20);
      final existingRecordStudent1 = AttendanceModel(
        attendanceId: 'class_math_student_1_2026-09-20',
        classId: 'class_math',
        className: 'Calculus',
        subjectName: 'Math',
        studentId: 'student_1',
        studentName: 'Student One',
        rollNumber: 'R01',
        batchId: 'batch_1',
        batchNumber: 'Batch 1',
        teacherId: 'teacher_1',
        date: '2026-09-20',
        startTime: '09:00 AM',
        endTime: '10:30 AM',
        status: 'absent',
        markedAt: pastDate,
      );

      // Initialize session with students
      provider.initializeAttendanceSession(
        testClass,
        [student1, student2],
        [existingRecordStudent1],
        sessionDate: pastDate,
      );

      // Verify student1 is absent (from log) and student2 is present (default)
      expect(provider.localAttendanceState['student_1'], 'absent');
      expect(provider.localAttendanceState['student_2'], 'present');

      // Now switch to another past date where neither has logs
      final otherDate = DateTime(2026, 9, 18);
      provider.syncSessionForDate(
        date: otherDate,
        allRecords: [],
        defaultStatus: 'present',
      );

      expect(provider.localAttendanceState['student_1'], 'present');
      expect(provider.localAttendanceState['student_2'], 'present');
    });
  });
}
