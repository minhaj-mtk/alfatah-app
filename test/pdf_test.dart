import 'package:flutter_test/flutter_test.dart';
import 'package:academic_management_system/models/student_model.dart';
import 'package:academic_management_system/models/attendance_model.dart';
import 'package:academic_management_system/services/attendance_pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AttendancePdfService generates valid monthly matrix pdf', () async {
    final students = [
      StudentModel(
        studentId: 'st_1',
        name: 'Ahmad Bilal',
        rollNumber: '01',
        batchId: 'b_1',
        batchName: 'Batch 8',
        createdAt: DateTime.now(),
      ),
      StudentModel(
        studentId: 'st_2',
        name: 'Zayd Al-Ansari',
        rollNumber: '02',
        batchId: 'b_1',
        batchName: 'Batch 8',
        createdAt: DateTime.now(),
      ),
    ];

    final records = [
      AttendanceModel(
        attendanceId: 'att_1',
        classId: 'c_1',
        studentId: 'st_1',
        studentName: 'Ahmad Bilal',
        rollNumber: '01',
        batchId: 'b_1',
        batchNumber: 'Batch 8',
        teacherId: 't_1',
        date: '2026-10-01',
        status: 'present',
        markedAt: DateTime.now(),
      ),
      AttendanceModel(
        attendanceId: 'att_2',
        classId: 'c_1',
        studentId: 'st_2',
        studentName: 'Zayd Al-Ansari',
        rollNumber: '02',
        batchId: 'b_1',
        batchNumber: 'Batch 8',
        teacherId: 't_1',
        date: '2026-10-01',
        status: 'absent',
        markedAt: DateTime.now(),
      ),
    ];

    final bytes = await AttendancePdfService.generateMonthlyMatrixPdf(
      institutionName: 'MASJID AL FATAH INTEGRATED DARS',
      institutionLocation: 'Pulamanthole, Malappuram',
      monthYearString: 'October 2026',
      year: 2026,
      month: 10,
      academicYear: '2025-2026',
      batchName: 'Batch 8',
      students: students,
      attendanceRecords: records,
    );

    final pdfString = String.fromCharCodes(bytes);
    
    // Verify MediaBox specifies horizontal landscape dimensions (width ~841.89, height ~595.27)
    final mediaBoxMatches = RegExp(r'/MediaBox\s*\[\s*0\s+0\s+([0-9.]+)\s+([0-9.]+)\s*\]').allMatches(pdfString).toList();
    expect(mediaBoxMatches.isNotEmpty, isTrue);
    final width = double.parse(mediaBoxMatches.first.group(1)!);
    final height = double.parse(mediaBoxMatches.first.group(2)!);
    expect(width > height, isTrue, reason: 'Page width must be greater than height for landscape orientation');
    expect((width - 841.88976).abs() < 1.0, isTrue, reason: 'Width must match A4 landscape width');
    expect((height - 595.27559).abs() < 1.0, isTrue, reason: 'Height must match A4 landscape height');

    // Verify no unwanted page rotation (such as 90, 180, or 270 degrees) was applied
    final rotateMatches = RegExp(r'/Rotate\s*(\d+)').allMatches(pdfString).toList();
    if (rotateMatches.isNotEmpty) {
      final rotateAngle = int.parse(rotateMatches.first.group(1)!);
      expect(rotateAngle == 0, isTrue, reason: 'Page rotation must be 0 to avoid inverted/sideways orientation');
    }

    expect(bytes.isNotEmpty, true);
    expect(bytes.length > 1000, true);
  });
}
