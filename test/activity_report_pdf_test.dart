import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:academic_management_system/models/attendance_model.dart';
import 'package:academic_management_system/models/mark_model.dart';
import 'package:academic_management_system/models/student_achievement_model.dart';
import 'package:academic_management_system/models/student_daily_report_model.dart';
import 'package:academic_management_system/models/student_model.dart';
import 'package:academic_management_system/models/student_weekly_sulook_model.dart';
import 'package:academic_management_system/services/daily_report_pdf_service.dart';
import 'package:academic_management_system/services/pdf_common_utils.dart';
import 'package:academic_management_system/services/student_progress_pdf_service.dart';
import 'package:academic_management_system/widgets/student_progress_report_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleStudent = StudentModel(
    studentId: 'st_1',
    name: 'Muhammed Suhail',
    rollNumber: '01',
    batchId: 'b_1',
    batchName: '8th Batch',
    createdAt: DateTime(2026, 1, 10),
  );

  final dailyReports = [
    StudentDailyReportModel(
      id: '2026-12-01_st_1',
      studentId: 'st_1',
      studentName: 'Muhammed Suhail',
      rollNumber: '01',
      batchId: 'b_1',
      batchName: '8th Batch',
      date: '2026-12-01',
      jamath: 'Done',
      haddadThasbeeh: 'Done',
      qirath: 'Done',
      classActive: 90,
      classDiscipline: 60,
      classPreviousLesson: 70,
    ),
    StudentDailyReportModel(
      id: '2026-12-02_st_1',
      studentId: 'st_1',
      studentName: 'Muhammed Suhail',
      rollNumber: '01',
      batchId: 'b_1',
      batchName: '8th Batch',
      date: '2026-12-02',
      jamath: 'Done',
      haddadThasbeeh: 'Partial',
      qirath: 'Done',
      classActive: 80,
      classDiscipline: 40,
      classPreviousLesson: 50,
    ),
  ];

  final weeklySulook = [
    StudentWeeklySulookModel(
      id: '2026-12-06_st_1',
      studentId: 'st_1',
      studentName: 'Muhammed Suhail',
      rollNumber: '01',
      batchId: 'b_1',
      batchName: '8th Batch',
      weekEndDate: '2026-12-06',
      weekLabel: 'Nov 30 - Dec 06',
      sulookScore: 70,
      remarks: 'Consistent effort throughout the week.',
    ),
  ];

  test('StudentProgressPdfService renders clean 2-page executive PDF',
      () async {
    final subjects = ['Fiqh', 'Tafsir', 'Hadith', 'Arabic', 'Tajweed'];
    final attendance = [
      for (var i = 0; i < subjects.length; i++) ...[
        AttendanceModel(
          attendanceId: 'att_${i}_1',
          classId: 'c_$i',
          subjectName: subjects[i],
          studentId: 'st_1',
          studentName: 'Muhammed Suhail',
          rollNumber: '01',
          batchId: 'b_1',
          batchNumber: '8th Batch',
          teacherId: 't_1',
          date: '2026-12-01',
          status: 'present',
          markedAt: DateTime(2026, 12, 1),
        ),
        AttendanceModel(
          attendanceId: 'att_${i}_2',
          classId: 'c_$i',
          subjectName: subjects[i],
          studentId: 'st_1',
          studentName: 'Muhammed Suhail',
          rollNumber: '01',
          batchId: 'b_1',
          batchNumber: '8th Batch',
          teacherId: 't_1',
          date: '2026-12-02',
          status: i == 0 ? 'absent' : 'present',
          markedAt: DateTime(2026, 12, 2),
        ),
      ],
    ];

    final marks = [
      for (var i = 0; i < 4; i++)
        MarkModel(
          markId: 'm_$i',
          studentId: 'st_1',
          studentName: 'Muhammed Suhail',
          rollNo: '01',
          classId: 'b_1',
          batch: '8th Batch',
          subject: subjects[i],
          examName: 'Mid-Term Exam',
          examDate: DateTime(2026, 12, 10),
          marksObtained: 80.0 + i * 3,
          maxMarks: 100.0,
          grade: 'A',
          updatedBy: 'Ustadh',
          updatedAt: DateTime(2026, 12, 10),
        ),
    ];

    final achievements = [
      StudentAchievement(
        id: 'ach_1',
        studentName: 'Muhammed Suhail',
        batchName: '8th Batch',
        achievementTitle: 'First Rank in Quiz Competition',
        description: 'Topped the monthly Islamic Quiz competition.',
        category: 'ACADEMIC',
        yearOrDate: '2026',
        photoUrl: '',
        sortOrder: 0,
        createdAt: Timestamp.fromDate(DateTime(2026, 12, 5)),
      ),
    ];

    final bundle = StudentProgressPdfBundle(
      student: sampleStudent,
      classes: const [],
      attendance: attendance,
      dailyReports: dailyReports,
      weeklySulook: weeklySulook,
      marks: marks,
      achievements: achievements,
    );

    final bytes = await StudentProgressPdfService.generateProgressReportPdf(
      bundle: bundle,
      scope: ProgressReportScope.forMonth(DateTime(2026, 12, 1)),
    );

    expect(bytes.length, greaterThan(1500));
    final pdfStr = String.fromCharCodes(bytes);
    expect(pdfStr.startsWith('%PDF'), isTrue);

    final mediaBoxes = RegExp(
      r'/MediaBox\s*\[\s*0\s+0\s+([0-9.]+)\s+([0-9.]+)\s*\]',
    ).allMatches(pdfStr).toList();
    expect(mediaBoxes.length, 2,
        reason: 'Standard executive report should fit cleanly on exactly 2 A4 pages');
  });

  test('StudentProgressPdfService falls back cleanly for long records',
      () async {
    final manyAttendance = [
      for (var i = 0; i < 10; i++)
        AttendanceModel(
          attendanceId: 'att_long_$i',
          classId: 'c_$i',
          subjectName: 'Kitab Subject ${i + 1}',
          studentId: 'st_1',
          studentName: 'Muhammed Suhail',
          rollNumber: '01',
          batchId: 'b_1',
          batchNumber: '8th Batch',
          teacherId: 't_1',
          date: '2026-12-01',
          status: 'present',
          markedAt: DateTime(2026, 12, 1),
        ),
    ];

    final manyMarks = [
      for (var i = 0; i < 20; i++)
        MarkModel(
          markId: 'm_long_$i',
          studentId: 'st_1',
          studentName: 'Muhammed Suhail',
          rollNo: '01',
          classId: 'b_1',
          batch: '8th Batch',
          subject: 'Subject ${i + 1}',
          examName: 'Assessment ${i + 1}',
          examDate: DateTime(2026, 12, 10),
          marksObtained: 78,
          maxMarks: 100,
          grade: 'B+',
          updatedBy: 'Ustadh',
          updatedAt: DateTime(2026, 12, 10),
        ),
    ];

    final bundle = StudentProgressPdfBundle(
      student: sampleStudent,
      classes: const [],
      attendance: manyAttendance,
      dailyReports: dailyReports,
      weeklySulook: weeklySulook,
      marks: manyMarks,
      achievements: const [],
    );

    final bytes = await StudentProgressPdfService.generateProgressReportPdf(
      bundle: bundle,
      scope: ProgressReportScope.forMonth(DateTime(2026, 12, 1)),
    );

    expect(bytes.length, greaterThan(1500));
    final pdfStr = String.fromCharCodes(bytes);
    expect(pdfStr.startsWith('%PDF'), isTrue);
  });

  test('DailyReportPdfService monthly summary renders batch & student cards cleanly',
      () async {
    final student2Daily = StudentDailyReportModel(
      id: '2026-12-01_st_2',
      studentId: 'st_2',
      studentName: 'Ahmad Zayd',
      rollNumber: '02',
      batchId: 'b_1',
      batchName: '8th Batch',
      date: '2026-12-01',
      jamath: 'Done',
      haddadThasbeeh: 'Absent',
      qirath: 'Partial',
      classActive: 75,
      classDiscipline: 88,
      classPreviousLesson: 92,
    );

    final bytes = await DailyReportPdfService.generateMonthlySummaryPdf(
      month: DateTime(2026, 12, 1),
      batchName: '8th Batch',
      monthDailyReports: [...dailyReports, student2Daily],
      monthSulookReports: weeklySulook,
    );

    expect(bytes.length, greaterThan(1000));
    final pdfStr = String.fromCharCodes(bytes);
    expect(pdfStr.startsWith('%PDF'), isTrue);

    final mediaBox = RegExp(
      r'/MediaBox\s*\[\s*0\s+0\s+([0-9.]+)\s+([0-9.]+)\s*\]',
    ).firstMatch(pdfStr);
    expect(mediaBox, isNotNull);
    final width = double.parse(mediaBox!.group(1)!);
    final height = double.parse(mediaBox.group(2)!);
    expect(height, greaterThan(width));
  });

  test('StudentProgressPdfService consolidates onto 1 page when fewer sections selected',
      () async {
    final bundle = StudentProgressPdfBundle(
      student: sampleStudent,
      classes: const [],
      attendance: const [],
      dailyReports: dailyReports,
      weeklySulook: weeklySulook,
      marks: [
        MarkModel(
          markId: 'm_only_1',
          studentId: 'st_1',
          studentName: 'Muhammed Suhail',
          rollNo: '01',
          classId: 'b_1',
          batch: '8th Batch',
          subject: 'Fiqh',
          examName: 'Mid-Term Exam',
          examDate: DateTime(2026, 12, 10),
          marksObtained: 85,
          maxMarks: 100,
          grade: 'A',
          updatedBy: 'Ustadh',
          updatedAt: DateTime(2026, 12, 10),
        ),
      ],
      achievements: const [],
    );

    final bytes = await StudentProgressPdfService.generateProgressReportPdf(
      bundle: bundle,
      scope: ProgressReportScope.forMonth(DateTime(2026, 12, 1)),
      sections: const ProgressReportSections(
        includeAttendance: false,
        includeAchievements: false,
      ),
    );

    expect(bytes.length, greaterThan(1000));
    final pdfStr = String.fromCharCodes(bytes);
    final mediaBoxes = RegExp(
      r'/MediaBox\s*\[\s*0\s+0\s+([0-9.]+)\s+([0-9.]+)\s*\]',
    ).allMatches(pdfStr).toList();
    expect(mediaBoxes.length, 1,
        reason: 'Subset of sections fitting in one page should not create an extra page');
  });

  testWidgets('StudentProgressReportSheet interactive section chips keep at least 1 selected',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StudentProgressReportSheet(student: sampleStudent),
        ),
      ),
    );

    expect(find.text('7 / 7'), findsOneWidget);
    expect(find.text('Tap sections to include or exclude from PDF'), findsOneWidget);

    for (final label in const [
      'Profile & Photo',
      'Attendance & Subjects',
      'Routine & Sulook %',
      'Internal Exam Marks',
      'Projects & Tasks',
      'Achievements',
    ]) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    expect(find.text('1 / 7'), findsOneWidget);

    // Attempt to deselect the final remaining chip ('Official Signatures')
    await tester.ensureVisible(find.text('Official Signatures'));
    await tester.tap(find.text('Official Signatures'));
    await tester.pumpAndSettle();

    expect(find.text('1 / 7'), findsOneWidget);
    expect(find.text('At least 1 section must remain selected.'), findsOneWidget);
  });

  test('Partial StudentDailyReportModel merges without overwriting & PdfActivitySulookSummary ignores null sections',
      () async {
    final partialMorning = StudentDailyReportModel.fromMap({
      'studentId': 'st_p1',
      'studentName': 'Tariq Ahmad',
      'rollNumber': '03',
      'batchId': 'b_1',
      'batchName': '8th Batch',
      'date': '2026-12-14',
      'jamath': 'Done',
      'remarks': 'On time',
    }, 'st_p1_2026-12-14');

    expect(partialMorning.hasJamath, isTrue);
    expect(partialMorning.hasHaddad, isFalse);
    expect(partialMorning.hasQirath, isFalse);
    expect(partialMorning.hasClassPerformance, isFalse);
    expect(partialMorning.classAverage, isNull);
    expect(partialMorning.isPartial, isTrue);
    expect(partialMorning.isComplete, isFalse);
    expect(partialMorning.completedSectionCount, 1);
    expect(partialMorning.pendingSectionCount, 3);

    final partialAfternoon = StudentDailyReportModel(
      id: 'st_p1_2026-12-14',
      studentId: 'st_p1',
      studentName: 'Tariq Ahmad',
      rollNumber: '03',
      batchId: 'b_1',
      batchName: '8th Batch',
      date: '2026-12-14',
      jamath: 'Absent', // Should NOT overwrite recorded Jamath when merging
      haddadThasbeeh: 'Partial',
      qirath: 'Done',
      classActive: 90,
      classDiscipline: 80,
      classPreviousLesson: 70,
      remarks: 'Good revision',
    );

    final merged = partialMorning.mergeNewSections(partialAfternoon);
    expect(merged.jamath, 'Done');
    expect(merged.haddadThasbeeh, 'Partial');
    expect(merged.qirath, 'Done');
    expect(merged.classActive, 90);
    expect(merged.classAverage, closeTo(80.0, 0.001));
    expect(merged.isComplete, isTrue);
    expect(merged.remarks, 'On time | Good revision');

    final summary = PdfActivitySulookSummary.fromReports(
      dailyReports: [
        partialMorning, // Only jamath: Done; others null (should NOT count as Absent/0)
        StudentDailyReportModel(
          id: 'st_p1_2026-12-15',
          studentId: 'st_p1',
          studentName: 'Tariq Ahmad',
          date: '2026-12-15',
          jamath: 'Partial',
          classActive: 80,
          classDiscipline: 80,
          classPreviousLesson: 80,
        ),
      ],
      weeklySulook: const [],
    );

    // Jamath: 1 Done (100) + 1 Partial (50) -> 75%
    expect(summary.routines[0].percent, closeTo(75.0, 0.001));
    // Haddad & Qirath never recorded -> percent is null (Not Recorded), NOT 0%
    expect(summary.routines[1].percent, isNull);
    expect(summary.routines[1].subLabel, 'Not Recorded');
    expect(summary.routines[2].percent, isNull);
    // Class avg strictly across the 1 recorded day -> 80.0% (NOT 40.0%)
    expect(summary.activeAvg, closeTo(80.0, 0.001));
    expect(summary.combinedClassAvg, closeTo(80.0, 0.001));

    final selectedBytes = await DailyReportPdfService.generateSelectedDatePdf(
      selectedDate: DateTime(2026, 12, 14),
      selectedWeekEnd: DateTime(2026, 12, 20),
      batchName: '8th Batch',
      dailyReports: [partialMorning],
      weekSulookReports: const [],
    );
    expect(selectedBytes.length, greaterThan(1000));
    expect(String.fromCharCodes(selectedBytes).startsWith('%PDF'), isTrue);

    final monthlyBytes = await DailyReportPdfService.generateMonthlySummaryPdf(
      month: DateTime(2026, 12, 1),
      batchName: '8th Batch',
      monthDailyReports: [partialMorning],
      monthSulookReports: const [],
    );
    expect(monthlyBytes.length, greaterThan(1000));
    expect(String.fromCharCodes(monthlyBytes).startsWith('%PDF'), isTrue);
  });
}
