import 'package:flutter_test/flutter_test.dart';
import 'package:academic_management_system/models/mark_model.dart';
import 'package:academic_management_system/models/student_model.dart';
import 'package:academic_management_system/models/student_project_model.dart';
import 'package:academic_management_system/services/project_report_pdf_service.dart';
import 'package:academic_management_system/services/student_progress_pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleStudent = StudentModel(
    studentId: 'st_proj_1',
    name: 'Muhammed Suhail',
    registerNumber: 'REG-2026-001',
    rollNumber: '01',
    batchId: 'b_1',
    batchName: '8th Batch',
    phone: '+91 90000 00000',
    email: 'suhail@alfatah.edu',
    status: 'active',
    createdAt: DateTime(2026, 1, 1),
  );

  test('StudentModel sorts strictly by numeric roll number then full name', () {
    StudentModel makeStudent(String id, String roll, String name) =>
        StudentModel(
          studentId: id,
          name: name,
          rollNumber: roll,
          batchId: 'b_1',
          batchName: '8th Batch',
          createdAt: DateTime(2026, 1, 1),
        );

    final roster = [
      makeStudent('s10', '10', 'Bilal'),
      makeStudent('s2', '2', 'Zayd'),
      makeStudent('s01', '01', 'Ahmad'),
      makeStudent('s9', '#9', 'Omar'),
      makeStudent('sNoRollB', '', 'Salman'),
      makeStudent('sNoRollA', '', 'Hasan'),
      makeStudent('s2tie', '02', 'Ameen'),
    ]..sort(StudentModel.compareByRollNumber);

    expect(
      roster.map((s) => s.studentId).toList(),
      equals(['s01', 's2tie', 's2', 's9', 's10', 'sNoRollA', 'sNoRollB']),
    );
  });

  test('StudentProjectModel computes status, overdue, score % and batch roll order', () {
    final today = DateTime.now();
    final yesterdayKey = StudentProjectModel.formatDateKey(
      today.subtract(const Duration(days: 2)),
    );
    final futureKey = StudentProjectModel.formatDateKey(
      today.add(const Duration(days: 5)),
    );

    final overduePending = StudentProjectModel(
      id: 'g1_st1',
      projectGroupId: 'g1',
      projectName: 'Tafseer Summary',
      studentId: 'st1',
      studentName: 'Ahmad',
      rollNumber: '10',
      assignedDate: '2026-12-01',
      dueDate: yesterdayKey,
      maxMarks: 50,
      status: 'Pending',
    );
    expect(overduePending.isPending, isTrue);
    expect(overduePending.isOverdue, isTrue);
    expect(overduePending.percentage, isNull);
    expect(overduePending.grade, equals('-'));

    final evaluatedProject = StudentProjectModel(
      id: 'g1_st2',
      projectGroupId: 'g1',
      projectName: 'Tafseer Summary',
      studentId: 'st2',
      studentName: 'Zayd',
      rollNumber: '2',
      assignedDate: '2026-12-01',
      dueDate: futureKey,
      submittedDate: '2026-12-10',
      maxMarks: 50,
      marksObtained: 45,
      status: 'Evaluated',
    );
    expect(evaluatedProject.isEvaluated, isTrue);
    expect(evaluatedProject.isOverdue, isFalse);
    expect(evaluatedProject.percentage, closeTo(90.0, 0.01));
    expect(evaluatedProject.grade, equals('A+'));

    final avg = StudentProjectModel.calculateAveragePercent([
      overduePending,
      evaluatedProject,
    ]);
    expect(avg, closeTo(90.0, 0.01));

    final list = [overduePending, evaluatedProject]
      ..sort(StudentProjectModel.compareByRollThenName);
    expect(list.first.rollNumber, equals('2'));
    expect(list.last.rollNumber, equals('10'));
  });

  test('ProjectReportPdfService exports batch & student project PDFs cleanly', () async {
    final records = [
      StudentProjectModel(
        id: 'grp1_st1',
        projectGroupId: 'grp1',
        projectName: 'Fiqh Kitab Research',
        taskDescription: 'Prepare handwritten summary of Bab al-Taharah.',
        studentId: 'st_1',
        studentName: 'Muhammed Suhail',
        rollNumber: '01',
        batchId: 'b_1',
        batchName: '8th Batch',
        assignedDate: '2026-12-01',
        dueDate: '2026-12-15',
        submittedDate: '2026-12-12',
        maxMarks: 100,
        marksObtained: 92,
        status: 'Evaluated',
        remarks: 'Well structured and neat citations.',
      ),
      StudentProjectModel(
        id: 'grp1_st2',
        projectGroupId: 'grp1',
        projectName: 'Fiqh Kitab Research',
        taskDescription: 'Prepare handwritten summary of Bab al-Taharah.',
        studentId: 'st_2',
        studentName: 'Ahmad Zayd',
        rollNumber: '02',
        batchId: 'b_1',
        batchName: '8th Batch',
        assignedDate: '2026-12-01',
        dueDate: '2026-12-15',
        submittedDate: '2026-12-13',
        maxMarks: 100,
        status: 'Submitted',
        submissionNote: 'Submitted notebook to Ustadh',
      ),
    ];

    final batchBytes = await ProjectReportPdfService.generateProjectBatchPdf(
      projectName: 'Fiqh Kitab Research',
      taskDescription: 'Prepare handwritten summary of Bab al-Taharah.',
      batchLabel: '8th Batch',
      assignedDate: '2026-12-01',
      dueDate: '2026-12-15',
      maxMarks: 100,
      records: records,
    );
    expect(batchBytes.length, greaterThan(1200));
    expect(String.fromCharCodes(batchBytes).startsWith('%PDF'), isTrue);

    final studentBytes =
        await ProjectReportPdfService.generateStudentProjectsPdf(
      student: sampleStudent,
      projects: [records.first],
    );
    expect(studentBytes.length, greaterThan(1200));
    expect(String.fromCharCodes(studentBytes).startsWith('%PDF'), isTrue);

    final bundle = StudentProgressPdfBundle(
      student: sampleStudent,
      classes: const [],
      attendance: const [],
      dailyReports: const [],
      weeklySulook: const [],
      marks: [
        MarkModel(
          markId: 'm_1',
          studentId: 'st_proj_1',
          studentName: 'Muhammed Suhail',
          rollNo: '01',
          classId: 'b_1',
          batch: '8th Batch',
          subject: 'Fiqh',
          examName: 'Mid-Term',
          examDate: DateTime(2026, 12, 10),
          marksObtained: 88,
          maxMarks: 100,
          grade: 'A',
          updatedBy: 'Ustadh',
          updatedAt: DateTime(2026, 12, 10),
        ),
      ],
      projects: [records.first],
      achievements: const [],
    );

    final progressBytes =
        await StudentProgressPdfService.generateProgressReportPdf(
      bundle: bundle,
      scope: ProgressReportScope.forMonth(DateTime(2026, 12, 1)),
    );
    expect(progressBytes.length, greaterThan(1500));
    expect(String.fromCharCodes(progressBytes).startsWith('%PDF'), isTrue);
  });
}
