import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/constants.dart';
import '../models/attendance_model.dart';
import '../models/class_model.dart';
import '../models/mark_model.dart';
import '../models/student_achievement_model.dart';
import '../models/student_daily_report_model.dart';
import '../models/student_model.dart';
import '../models/student_project_model.dart';
import '../models/student_weekly_sulook_model.dart';
import '../utils/cloudinary_utils.dart';
import 'daily_report_service.dart';
import 'pdf_common_utils.dart';
import 'project_service.dart';

/// Time scope for generating a student's Comprehensive Progress Report PDF.
class ProgressReportScope {
  final bool isAllTime;
  final DateTime? month;

  const ProgressReportScope._({
    required this.isAllTime,
    this.month,
  });

  factory ProgressReportScope.allTime() =>
      const ProgressReportScope._(isAllTime: true);

  factory ProgressReportScope.forMonth(DateTime date) => ProgressReportScope._(
        isAllTime: false,
        month: DateTime(date.year, date.month, 1),
      );

  String get periodLabel => isAllTime
      ? 'All-Time / Academic Year'
      : DateFormat('MMMM yyyy').format(month!);

  String? get monthKey =>
      isAllTime || month == null ? null : DateFormat('yyyy-MM').format(month!);

  String get fileSlug => isAllTime
      ? 'Academic_Year'
      : DateFormat('yyyy_MM').format(month!);
}

/// Controls which official sections are rendered in the Progress Report PDF.
class ProgressReportSections {
  final bool includeProfile;
  final bool includeAttendance;
  final bool includeActivity;
  final bool includeInternalMarks;
  final bool includeProjects;
  final bool includeAchievements;
  final bool includeSignatures;

  const ProgressReportSections({
    this.includeProfile = true,
    this.includeAttendance = true,
    this.includeActivity = true,
    this.includeInternalMarks = true,
    this.includeProjects = true,
    this.includeAchievements = true,
    this.includeSignatures = true,
  });

  int get selectedCount => [
        includeProfile,
        includeAttendance,
        includeActivity,
        includeInternalMarks,
        includeProjects,
        includeAchievements,
        includeSignatures,
      ].where((v) => v).length;

  ProgressReportSections copyWith({
    bool? includeProfile,
    bool? includeAttendance,
    bool? includeActivity,
    bool? includeInternalMarks,
    bool? includeProjects,
    bool? includeAchievements,
    bool? includeSignatures,
  }) {
    return ProgressReportSections(
      includeProfile: includeProfile ?? this.includeProfile,
      includeAttendance: includeAttendance ?? this.includeAttendance,
      includeActivity: includeActivity ?? this.includeActivity,
      includeInternalMarks: includeInternalMarks ?? this.includeInternalMarks,
      includeProjects: includeProjects ?? this.includeProjects,
      includeAchievements: includeAchievements ?? this.includeAchievements,
      includeSignatures: includeSignatures ?? this.includeSignatures,
    );
  }
}

class _SubjectAttendanceRow {
  final String subject;
  final int held;
  final int present;
  final int absent;

  const _SubjectAttendanceRow({
    required this.subject,
    required this.held,
    required this.present,
    required this.absent,
  });

  double get rate => held > 0 ? (present / held) * 100.0 : 0.0;
}

class StudentProgressPdfBundle {
  final StudentModel student;
  final List<ClassModel> classes;
  final List<AttendanceModel> attendance;
  final List<StudentDailyReportModel> dailyReports;
  final List<StudentWeeklySulookModel> weeklySulook;
  final List<MarkModel> marks;
  final List<StudentProjectModel> projects;
  final List<StudentAchievement> achievements;
  final pw.MemoryImage? logoImage;
  final pw.MemoryImage? studentPhoto;

  const StudentProgressPdfBundle({
    required this.student,
    required this.classes,
    required this.attendance,
    required this.dailyReports,
    required this.weeklySulook,
    required this.marks,
    this.projects = const [],
    required this.achievements,
    this.logoImage,
    this.studentPhoto,
  });
}

/// Official A4 Progress Report PDF generator for Al Fatah Integrated Dars.
class StudentProgressPdfService {
  StudentProgressPdfService._();

  static const PdfColor _emerald = PdfColor(0.114, 0.263, 0.078); // #1D4314
  static const PdfColor _emeraldLight = PdfColor(0.910, 0.961, 0.914); // #E8F5E9
  static const PdfColor _emeraldTint = PdfColor(0.969, 0.984, 0.969);
  static const PdfColor _gold = PdfColor(0.753, 0.569, 0.110);
  static const PdfColor _slateDark = PdfColor(0.059, 0.090, 0.165); // #0F172A
  static const PdfColor _slateMuted = PdfColor(0.392, 0.455, 0.545); // #64748B
  static const PdfColor _border = PdfColor(0.863, 0.894, 0.875);
  static const PdfColor _danger = PdfColor(0.725, 0.110, 0.110);
  static const PdfColor _dangerBg = PdfColor(0.996, 0.925, 0.925);

  /// Generates clean sanitized filename `<StudentName>_Progress_Report_<Scope>.pdf`.
  static String buildFileName(
    StudentModel student,
    ProgressReportScope scope,
  ) {
    final rawName = student.name.trim().isNotEmpty ? student.name.trim() : 'Student';
    final safeName = rawName
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    return '${safeName}_Progress_Report_${scope.fileSlug}.pdf';
  }

  /// Replaces characters outside WinAnsi Helvetica range cleanly so built-in
  /// PDF fonts never throw glyph errors or render missing boxes.
  static String _pdfText(String raw) {
    final normalized = raw
        .replaceAll('\u2022', '|')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u00A0', ' ');
    final buffer = StringBuffer();
    for (final rune in normalized.runes) {
      if ((rune >= 0x20 && rune <= 0x7E) ||
          (rune >= 0xA0 && rune <= 0xFF) ||
          rune == 0x0A) {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString().trim();
  }

  /// Fetches all student records (attendance, daily & Sulook reports, marks,
  /// achievements, emblem, and photo) in parallel from Firestore.
  static Future<StudentProgressPdfBundle> fetchBundle({
    required StudentModel student,
    required List<ClassModel> classes,
  }) async {
    final db = FirebaseFirestore.instance;
    final dailyService = DailyReportService();
    final projectService = ProjectService();

    final results = await Future.wait<dynamic>([
      db
          .collection(AppConstants.attendanceCollection)
          .where('studentId', isEqualTo: student.studentId)
          .get(),
      dailyService.fetchDailyReportsForStudent(student.studentId),
      dailyService.fetchWeeklySulookForStudent(student.studentId),
      db
          .collection(AppConstants.marksCollection)
          .where('studentId', isEqualTo: student.studentId)
          .get(),
      db.collection(AppConstants.studentAchievementsCollection).get(),
      projectService.fetchProjectsForStudent(student.studentId),
      _loadAssetEmblem(),
      _loadRemoteImage(student.photoUrl),
    ]);

    final attSnap = results[0] as QuerySnapshot<Map<String, dynamic>>;
    final attendance = attSnap.docs
        .map((d) => AttendanceModel.fromMap(d.data(), d.id))
        .toList();

    final dailyReports = results[1] as List<StudentDailyReportModel>;
    final weeklySulook = results[2] as List<StudentWeeklySulookModel>;

    final markSnap = results[3] as QuerySnapshot<Map<String, dynamic>>;
    final marks = markSnap.docs
        .map((d) => MarkModel.fromFirestore(d))
        .toList()
      ..sort((a, b) => b.examDate.compareTo(a.examDate));

    final achSnap = results[4] as QuerySnapshot<Map<String, dynamic>>;
    final achievements = achSnap.docs
        .map((d) => StudentAchievement.fromFirestore(d))
        .where((a) => _matchesStudentAchievement(a, student))
        .toList()
      ..sort((a, b) {
        final orderCmp = a.sortOrder.compareTo(b.sortOrder);
        if (orderCmp != 0) return orderCmp;
        return b.createdAt.compareTo(a.createdAt);
      });

    final projects = results[5] as List<StudentProjectModel>;

    return StudentProgressPdfBundle(
      student: student,
      classes: classes,
      attendance: attendance,
      dailyReports: dailyReports,
      weeklySulook: weeklySulook,
      marks: marks,
      projects: projects,
      achievements: achievements,
      logoImage: results[6] as pw.MemoryImage?,
      studentPhoto: results[7] as pw.MemoryImage?,
    );
  }

  static bool _matchesStudentAchievement(
    StudentAchievement a,
    StudentModel student,
  ) {
    final aName = a.studentName.trim().toLowerCase();
    final sName = student.name.trim().toLowerCase();
    if (aName.isEmpty || sName.isEmpty || aName != sName) return false;

    final aBatch = a.batchName.trim().toLowerCase();
    final sBatch = student.batchName.trim().toLowerCase();
    if (aBatch.isNotEmpty && sBatch.isNotEmpty && aBatch != sBatch) {
      return sBatch.contains(aBatch) || aBatch.contains(sBatch);
    }
    return true;
  }

  static Future<pw.MemoryImage?> _loadAssetEmblem() async {
    for (final asset in const [
      'assets/images/logo_icon.png',
      'assets/images/masjid_emblem.png',
    ]) {
      try {
        final bytes = await rootBundle.load(asset);
        return pw.MemoryImage(bytes.buffer.asUint8List());
      } catch (_) {}
    }
    return null;
  }

  static Future<pw.MemoryImage?> _loadRemoteImage(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return null;
    final optimized = optimizeCloudinaryUrl(
      trimmed,
      width: 300,
      format: 'jpg',
    );
    for (final candidate in {optimized, trimmed}) {
      try {
        final resp = await http
            .get(Uri.parse(candidate))
            .timeout(const Duration(seconds: 6));
        if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
          return pw.MemoryImage(resp.bodyBytes);
        }
      } catch (_) {}
    }
    return null;
  }

  /// Generates official A4 PDF bytes for [bundle], [scope], and [sections].
  static Future<Uint8List> generateProgressReportPdf({
    required StudentProgressPdfBundle bundle,
    required ProgressReportScope scope,
    ProgressReportSections sections = const ProgressReportSections(),
  }) async {
    final student = bundle.student;
    final generatedOn = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    final monthKey = scope.monthKey;

    final pdf = pw.Document(
      title: 'Progress Report - ${_pdfText(student.name)}',
      author: 'AL FATAH INTEGRATED DARS',
      subject: 'Student Comprehensive Progress Report (${scope.periodLabel})',
    );

    // Filter Attendance for period (keep overall for context if monthly)
    final periodAttendance = monthKey != null
        ? bundle.attendance.where((a) {
            if (a.date.isNotEmpty) return a.date.startsWith(monthKey);
            return DateFormat('yyyy-MM').format(a.markedAt) == monthKey;
          }).toList()
        : bundle.attendance;
    final attRateOverall = bundle.attendance.isNotEmpty
        ? (bundle.attendance.where((a) => a.isPresent).length /
                bundle.attendance.length) *
            100.0
        : null;

    final attHeld = periodAttendance.length;
    final attPresent = periodAttendance.where((a) => a.isPresent).length;
    final attAbsent = attHeld - attPresent;
    final attRate = attHeld > 0 ? (attPresent / attHeld) * 100.0 : null;
    final subjectRows = _buildSubjectAttendanceRows(
      periodAttendance,
      bundle.classes,
    );

    // Filter Daily Activity & Weekly Sulook reports for period
    final periodDaily = monthKey != null
        ? bundle.dailyReports.where((r) => r.date.startsWith(monthKey)).toList()
        : bundle.dailyReports;
    final periodWeekly = monthKey != null
        ? bundle.weeklySulook
            .where((w) => w.weekEndDate.startsWith(monthKey))
            .toList()
        : bundle.weeklySulook;

    final activitySummary = PdfActivitySulookSummary.fromReports(
      dailyReports: periodDaily,
      weeklySulook: periodWeekly,
    );

    // Internal vs External marks (average strictly from Internal exams)
    final internalMarks = MarkModel.filterInternalMarks(bundle.marks);
    final externalMarks =
        bundle.marks.where((m) => !m.isInternalExam).toList();
    final internalAvgPct =
        MarkModel.calculateInternalAveragePercent(internalMarks);

    const pageMargin = pw.EdgeInsets.fromLTRB(24, 18, 24, 16);
    var sectionNum = 0;
    String nextSectionHeading(String title) {
      sectionNum++;
      return '$sectionNum. $title';
    }

    final activityTitle = monthKey != null
        ? 'MONTHLY ACTIVITY & SULOOK REPORT (${_pdfText(scope.periodLabel)})'
        : 'ACTIVITY & SULOOK REPORT SUMMARY (${_pdfText(scope.periodLabel)})';

    // Build selected sections with dynamic sequential numbering (1, 2, 3...)
    final earlyWidgets = <pw.Widget>[];
    if (sections.includeProfile) {
      earlyWidgets.add(_buildStudentProfileBox(student, bundle.studentPhoto));
    }
    if (sections.includeAttendance) {
      if (earlyWidgets.isNotEmpty) earlyWidgets.add(pw.SizedBox(height: 8));
      earlyWidgets.add(_buildSectionHeading(nextSectionHeading('ATTENDANCE SUMMARY & RATE')));
      earlyWidgets.add(pw.SizedBox(height: 5));
      earlyWidgets.add(
        _buildAttendanceSummarySection(
          periodLabel: scope.periodLabel,
          rate: attRate,
          overallRate: monthKey != null ? attRateOverall : null,
          held: attHeld,
          present: attPresent,
          absent: attAbsent,
          subjectRows: subjectRows,
        ),
      );
    }
    if (sections.includeActivity) {
      if (earlyWidgets.isNotEmpty) earlyWidgets.add(pw.SizedBox(height: 8));
      earlyWidgets.add(_buildSectionHeading(nextSectionHeading(activityTitle)));
      earlyWidgets.add(pw.SizedBox(height: 5));
      earlyWidgets.addAll(
        PdfCommonUtils.buildActivitySulookCards(
          summary: activitySummary,
          isMonthly: monthKey != null,
          sideBySideTopCards: false,
          dense: true,
          emptyMessage:
              'No Daily Activity or Weekly Sulook evaluations recorded for ${scope.periodLabel}.',
        ),
      );
    }

    final lateWidgets = <pw.Widget>[];
    if (sections.includeInternalMarks) {
      lateWidgets.add(
        _buildSectionHeading(nextSectionHeading('INTERNAL EXAMINATION RESULTS')),
      );
      lateWidgets.add(pw.SizedBox(height: 6));
      lateWidgets.add(_buildInternalMarksTable(internalMarks, internalAvgPct));
      if (externalMarks.isNotEmpty) {
        lateWidgets.add(pw.SizedBox(height: 10));
        lateWidgets.add(_buildExternalQualificationsSection(externalMarks));
      }
    }
    if (sections.includeProjects) {
      if (lateWidgets.isNotEmpty) lateWidgets.add(pw.SizedBox(height: 11));
      lateWidgets.add(
        pw.Container(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _buildSectionHeading(
                nextSectionHeading('PROJECTS & ASSIGNMENTS'),
              ),
              pw.SizedBox(height: 6),
              _buildProjectsSection(bundle.projects),
            ],
          ),
        ),
      );
    }
    if (sections.includeAchievements) {
      if (lateWidgets.isNotEmpty) lateWidgets.add(pw.SizedBox(height: 12));
      lateWidgets.add(
        pw.Container(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _buildSectionHeading(
                nextSectionHeading('STUDENT ACHIEVEMENTS & AWARDS'),
              ),
              pw.SizedBox(height: 6),
              _buildAchievementsSection(bundle.achievements),
            ],
          ),
        ),
      );
    }

    // Estimate vertical points to pick clean 1-page flow vs 2-page split
    final double profilePt = sections.includeProfile ? 88.0 : 0.0;
    final double attendancePt = !sections.includeAttendance
        ? 0.0
        : (68.0 + (subjectRows.isEmpty ? 18.0 : 22.0 + subjectRows.length * 16.5));
    final double activityPt = !sections.includeActivity
        ? 0.0
        : (!activitySummary.hasAnyData
            ? 56.0
            : (30.0 +
                (activitySummary.daysLogged > 0 ? 228.0 : 48.0) +
                68.0 +
                activitySummary.weeklyRemarksNotes.length * 15.0));
    final double marksPt = !sections.includeInternalMarks
        ? 0.0
        : (34.0 +
            (internalMarks.isEmpty
                ? 36.0
                : 24.0 + internalMarks.length * 17.5 + 30.0) +
            (externalMarks.isEmpty
                ? 0.0
                : 46.0 + externalMarks.length * 18.5));
    final double projectsPt = !sections.includeProjects
        ? 0.0
        : (36.0 +
            (bundle.projects.isEmpty
                ? 36.0
                : 24.0 + bundle.projects.length * 17.5 + 30.0));
    final double achievementsPt = !sections.includeAchievements
        ? 0.0
        : (36.0 +
            (bundle.achievements.isEmpty
                ? 36.0
                : 18.0 + bundle.achievements.length * 36.0));
    final double signaturesPt = sections.includeSignatures ? 58.0 : 0.0;

    final double totalEstimatedPt = profilePt +
        attendancePt +
        activityPt +
        marksPt +
        projectsPt +
        achievementsPt +
        signaturesPt;

    // Combine cleanly on 1 single page whenever fewer sections are selected
    // and they fit comfortably without forcing a split or blank page 2;
    // when late assessment sections run alongside BOTH Attendance & Routine,
    // keep them cleanly starting at top of Page 2.
    final forceTwoPageExecutiveSplit = (sections.includeInternalMarks ||
            sections.includeProjects) &&
        sections.includeAttendance &&
        sections.includeActivity;

    final allWidgets = <pw.Widget>[
      ...earlyWidgets,
      if (earlyWidgets.isNotEmpty && lateWidgets.isNotEmpty)
        pw.SizedBox(height: 10),
      ...lateWidgets,
    ];

    if (!forceTwoPageExecutiveSplit && totalEstimatedPt <= 665.0) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pageMargin,
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _buildHeader(
                logoImage: bundle.logoImage,
                periodLabel: scope.periodLabel,
                studentName: student.name,
                generatedOn: generatedOn,
                compact: false,
              ),
              ...allWidgets,
              pw.Spacer(),
              if (sections.includeSignatures) ...[
                _buildSignaturesBlock(),
                pw.SizedBox(height: 6),
              ],
              _buildFooter(context),
            ],
          ),
        ),
      );
      return pdf.save();
    }

    // If only Page 1 has no content (e.g., Internal Marks + Achievements > 665pt),
    // paginate them directly without an empty Page 1.
    if (earlyWidgets.isEmpty) {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: pageMargin,
          header: (context) => _buildHeader(
            logoImage: bundle.logoImage,
            periodLabel: scope.periodLabel,
            studentName: student.name,
            generatedOn: generatedOn,
            compact: context.pageNumber > 1,
          ),
          footer: (context) => _buildFooter(context),
          build: (context) => [
            ...lateWidgets,
            if (sections.includeSignatures) ...[
              pw.SizedBox(height: 16),
              _buildSignaturesBlock(),
            ],
          ],
        ),
      );
      return pdf.save();
    }

    // Standard 2-Page Executive Layout:
    // Page 1 = Early sections (Profile, Attendance, Monthly Activity)
    final double page1BodyPt = profilePt + attendancePt + activityPt;
    final bool hasLateContent =
        lateWidgets.isNotEmpty || sections.includeSignatures;
    final double singlePage1Limit = hasLateContent ? 695.0 : 635.0;

    if (page1BodyPt <= singlePage1Limit && subjectRows.length <= 7) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pageMargin,
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _buildHeader(
                logoImage: bundle.logoImage,
                periodLabel: scope.periodLabel,
                studentName: student.name,
                generatedOn: generatedOn,
                compact: false,
              ),
              ...earlyWidgets,
              pw.Spacer(),
              if (!hasLateContent) ...[
                if (sections.includeSignatures) _buildSignaturesBlock(),
                pw.SizedBox(height: 6),
              ],
              _buildFooter(context),
            ],
          ),
        ),
      );
    } else {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: pageMargin,
          header: (context) => _buildHeader(
            logoImage: bundle.logoImage,
            periodLabel: scope.periodLabel,
            studentName: student.name,
            generatedOn: generatedOn,
            compact: context.pageNumber > 1,
          ),
          footer: (context) => _buildFooter(context),
          build: (context) => [
            ...earlyWidgets,
            if (!hasLateContent && sections.includeSignatures) ...[
              pw.SizedBox(height: 16),
              _buildSignaturesBlock(),
            ],
          ],
        ),
      );
    }

    if (!hasLateContent) {
      return pdf.save();
    }

    // Page 2 = Late sections (Internal Exam Results, Projects, Achievements & Signatures)
    final double page2TotalPt =
        marksPt + projectsPt + achievementsPt + signaturesPt;
    if (page2TotalPt <= 710.0) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pageMargin,
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _buildHeader(
                logoImage: bundle.logoImage,
                periodLabel: scope.periodLabel,
                studentName: student.name,
                generatedOn: generatedOn,
                compact: true,
              ),
              ...lateWidgets,
              pw.Spacer(),
              if (sections.includeSignatures) ...[
                _buildSignaturesBlock(),
                pw.SizedBox(height: 6),
              ],
              _buildFooter(context),
            ],
          ),
        ),
      );
    } else {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: pageMargin,
          header: (context) => _buildHeader(
            logoImage: bundle.logoImage,
            periodLabel: scope.periodLabel,
            studentName: student.name,
            generatedOn: generatedOn,
            compact: true,
          ),
          footer: (context) => _buildFooter(context),
          build: (context) => [
            ...lateWidgets,
            if (sections.includeSignatures) ...[
              pw.SizedBox(height: 16),
              _buildSignaturesBlock(),
            ],
          ],
        ),
      );
    }

    return pdf.save();
  }

  static List<_SubjectAttendanceRow> _buildSubjectAttendanceRows(
    List<AttendanceModel> records,
    List<ClassModel> classes,
  ) {
    if (records.isEmpty) return const [];
    final classMap = <String, ClassModel>{
      for (final c in classes) c.classId: c,
    };
    final grouped = <String, List<AttendanceModel>>{};
    for (final r in records) {
      final cls = classMap[r.classId];
      final resolvedSubject = r.subjectName.trim().isNotEmpty
          ? r.subjectName.trim()
          : (cls != null && cls.subject.trim().isNotEmpty
              ? cls.subject.trim()
              : (r.className.trim().isNotEmpty
                  ? r.className.trim()
                  : 'General Class'));
      grouped.putIfAbsent(resolvedSubject, () => []).add(r);
    }

    final rows = grouped.entries.map((entry) {
      final held = entry.value.length;
      final present = entry.value.where((a) => a.isPresent).length;
      return _SubjectAttendanceRow(
        subject: entry.key,
        held: held,
        present: present,
        absent: held - present,
      );
    }).toList()
      ..sort((a, b) => a.subject.toLowerCase().compareTo(b.subject.toLowerCase()));
    return rows;
  }

  static pw.Widget _buildHeader({
    required pw.MemoryImage? logoImage,
    required String periodLabel,
    String studentName = '',
    required String generatedOn,
    required bool compact,
  }) {
    if (compact) {
      final rightLabel = studentName.trim().isNotEmpty
          ? '${_pdfText(studentName)} | ${_pdfText(periodLabel)}'
          : 'Period: ${_pdfText(periodLabel)}';
      return pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 10),
        padding: const pw.EdgeInsets.only(bottom: 5),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: _emerald, width: 1.0),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'AL FATAH INTEGRATED DARS | Masjidul Fatah, Pulamanthole',
              style: const pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _emerald,
              ),
            ),
            pw.Text(
              rightLabel,
              style: const pw.TextStyle(fontSize: 8, color: _slateMuted),
            ),
          ],
        ),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: pw.BoxDecoration(
            color: _emerald,
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logoImage != null)
                pw.Container(
                  width: 38,
                  height: 38,
                  padding: const pw.EdgeInsets.all(2.5),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                )
              else
                pw.Container(
                  width: 38,
                  height: 38,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Text(
                    'AF',
                    style: const pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                      color: _emerald,
                    ),
                  ),
                ),
              pw.SizedBox(width: 11),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'AL FATAH INTEGRATED DARS',
                      style: const pw.TextStyle(
                        fontSize: 14.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                        letterSpacing: 0.6,
                      ),
                    ),
                    pw.SizedBox(height: 1.5),
                    pw.Text(
                      'Masjidul Fatah, Pulamanthole',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColor(0.82, 0.94, 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4.5,
                ),
                decoration: pw.BoxDecoration(
                  color: const PdfColor(0.18, 0.38, 0.14),
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: _gold, width: 0.8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'PERIOD',
                      style: const pw.TextStyle(
                        fontSize: 6.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor(0.99, 0.90, 0.54),
                      ),
                    ),
                    pw.Text(
                      _pdfText(periodLabel),
                      style: const pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
          decoration: pw.BoxDecoration(
            color: _emeraldLight,
            borderRadius: pw.BorderRadius.circular(5),
            border: pw.Border.all(color: _border, width: 0.6),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'STUDENT COMPREHENSIVE PROGRESS REPORT',
                style: const pw.TextStyle(
                  fontSize: 9.2,
                  fontWeight: pw.FontWeight.bold,
                  color: _emerald,
                  letterSpacing: 0.5,
                ),
              ),
              pw.Text(
                'Generated: $generatedOn',
                style: const pw.TextStyle(fontSize: 7.5, color: _slateMuted),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 7),
      ],
    );
  }

  static pw.Widget _buildStudentProfileBox(
    StudentModel student,
    pw.MemoryImage? photo,
  ) {
    final initials = student.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return pw.Container(
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        color: _emeraldTint,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _border, width: 0.8),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Photo or Initials Box
          pw.Container(
            width: 52,
            height: 60,
            decoration: pw.BoxDecoration(
              color: _emeraldLight,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _emerald, width: 0.8),
            ),
            child: photo != null
                ? pw.ClipRRect(
                    horizontalRadius: 6,
                    verticalRadius: 6,
                    child: pw.Image(photo, fit: pw.BoxFit.cover),
                  )
                : pw.Center(
                    child: pw.Text(
                      initials.isNotEmpty ? initials : 'ST',
                      style: const pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                        color: _emerald,
                      ),
                    ),
                  ),
          ),
          pw.SizedBox(width: 12),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        _pdfText(student.name).toUpperCase(),
                        style: const pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: _slateDark,
                        ),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: pw.BoxDecoration(
                        color: student.status.toLowerCase() == 'active'
                            ? _emeraldLight
                            : PdfColors.grey200,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Text(
                        student.status.toUpperCase(),
                        style: pw.TextStyle(
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          color: student.status.toLowerCase() == 'active'
                              ? _emerald
                              : _slateMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 6),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildProfileKv(
                            'Admission No',
                            student.registerNumber.isNotEmpty
                                ? student.registerNumber
                                : 'Pending',
                          ),
                          _buildProfileKv(
                            'Roll Number',
                            student.rollNumber.isNotEmpty
                                ? student.rollNumber
                                : '-',
                          ),
                          _buildProfileKv(
                            'Batch / Class',
                            student.batchName.isNotEmpty
                                ? student.batchName
                                : '-',
                          ),
                          _buildProfileKv(
                            'Date of Birth',
                            student.dobFormatted.isNotEmpty
                                ? student.dobFormatted
                                : 'Not Specified',
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildProfileKv(
                            'Guardian Contact',
                            student.phone.trim().isNotEmpty
                                ? student.phone.trim()
                                : 'Not Provided',
                          ),
                          _buildProfileKv(
                            'Place / Address',
                            student.place.trim().isNotEmpty
                                ? student.place.trim()
                                : 'Not Provided',
                          ),
                          _buildProfileKv(
                            'Email',
                            student.email.trim().isNotEmpty
                                ? student.email.trim()
                                : '-',
                          ),
                          _buildProfileKv(
                            'Enrolled On',
                            DateFormat('dd MMM yyyy').format(student.createdAt),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildProfileKv(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1.8),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$label: ',
              style: const pw.TextStyle(fontSize: 8, color: _slateMuted),
            ),
            pw.TextSpan(
              text: _pdfText(value),
              style: const pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _slateDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildSectionHeading(String title) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: const pw.BoxDecoration(
        color: _emeraldLight,
        border: pw.Border(
          left: pw.BorderSide(color: _emerald, width: 3),
        ),
      ),
      child: pw.Text(
        title,
        style: const pw.TextStyle(
          fontSize: 9.5,
          fontWeight: pw.FontWeight.bold,
          color: _emerald,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  static pw.Widget _buildAttendanceSummarySection({
    required String periodLabel,
    required double? rate,
    required double? overallRate,
    required int held,
    required int present,
    required int absent,
    required List<_SubjectAttendanceRow> subjectRows,
  }) {
    final rateText = rate != null ? '${rate.toStringAsFixed(1)}%' : 'N/A';

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          children: [
            _buildStatTile('Attendance Rate', rateText, highlight: true),
            pw.SizedBox(width: 8),
            _buildStatTile('Classes Held', '$held'),
            pw.SizedBox(width: 8),
            _buildStatTile('Attended', '$present'),
            pw.SizedBox(width: 8),
            _buildStatTile('Absent', '$absent', warn: absent > 0),
          ],
        ),
        if (overallRate != null) ...[
          pw.SizedBox(height: 4),
          pw.Text(
            'Period: ${_pdfText(periodLabel)} | Cumulative All-Time Attendance Rate: ${overallRate.toStringAsFixed(1)}%',
            style: const pw.TextStyle(fontSize: 7.5, color: _slateMuted),
          ),
        ],
        if (subjectRows.isNotEmpty) ...[
          pw.SizedBox(height: 5),
          pw.Table(
            border: pw.TableBorder.all(color: _border, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(3.2),
              1: pw.FixedColumnWidth(44),
              2: pw.FixedColumnWidth(48),
              3: pw.FixedColumnWidth(46),
              4: pw.FixedColumnWidth(58),
            },
            defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _emerald),
                children: [
                  _tableHeader('Subject / Kitab', alignLeft: true),
                  _tableHeader('Held'),
                  _tableHeader('Present'),
                  _tableHeader('Absent'),
                  _tableHeader('Rate (%)'),
                ],
              ),
              ...subjectRows.asMap().entries.map((e) {
                final row = e.value;
                final bg = e.key % 2 == 0 ? PdfColors.white : _emeraldTint;
                return pw.TableRow(
                  decoration: pw.BoxDecoration(color: bg),
                  children: [
                    _tableCell(_pdfText(row.subject), alignLeft: true, bold: true),
                    _tableCell('${row.held}'),
                    _tableCell('${row.present}', color: _emerald, bold: true),
                    _tableCell(
                      '${row.absent}',
                      color: row.absent > 0 ? _danger : _slateDark,
                    ),
                    _tableCell('${row.rate.toStringAsFixed(1)}%', bold: true),
                  ],
                );
              }),
            ],
          ),
        ] else ...[
          pw.SizedBox(height: 4),
          pw.Text(
            'No class attendance records logged for ${_pdfText(periodLabel)}.',
            style: const pw.TextStyle(fontSize: 8, color: _slateMuted),
          ),
        ],
      ],
    );
  }

  static pw.Widget _buildStatTile(
    String label,
    String value, {
    bool highlight = false,
    bool warn = false,
  }) {
    final bg = warn
        ? _dangerBg
        : (highlight ? _emeraldLight : _emeraldTint);
    final valColor = warn ? _danger : (highlight ? _emerald : _slateDark);
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: pw.BoxDecoration(
          color: bg,
          borderRadius: pw.BorderRadius.circular(5),
          border: pw.Border.all(color: _border, width: 0.6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: valColor,
              ),
            ),
            pw.SizedBox(height: 1.5),
            pw.Text(
              label,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7.2, color: _slateMuted),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildInternalMarksTable(
    List<MarkModel> internalMarks,
    double? internalAvgPct,
  ) {
    if (internalMarks.isEmpty) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: PdfCommonUtils.cardSurface,
          borderRadius: pw.BorderRadius.circular(10),
          border: pw.Border.all(color: PdfCommonUtils.cardBorder, width: 0.7),
        ),
        child: pw.Text(
          'No Internal Examination results published yet.',
          style: const pw.TextStyle(fontSize: 8.5, color: _slateMuted),
        ),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Table(
          border: pw.TableBorder.all(color: _border, width: 0.5),
          columnWidths: const {
            0: pw.FlexColumnWidth(1.9),
            1: pw.FlexColumnWidth(1.7),
            2: pw.FixedColumnWidth(72),
            3: pw.FixedColumnWidth(68),
            4: pw.FixedColumnWidth(54),
            5: pw.FixedColumnWidth(76),
          },
          defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _emerald),
              children: [
                _tableHeader('Exam Name', alignLeft: true),
                _tableHeader('Subject / Kitab', alignLeft: true),
                _tableHeader('Date'),
                _tableHeader('Marks'),
                _tableHeader('Percent'),
                _tableHeader('Grade / Status'),
              ],
            ),
            ...internalMarks.asMap().entries.map((entry) {
              final m = entry.value;
              final pct = m.effectivePercentage;
              final passed = pct >= 30.0 &&
                  m.grade.toUpperCase() != 'E' &&
                  m.grade.toUpperCase() != 'F';
              final bg = entry.key % 2 == 0 ? PdfColors.white : _emeraldTint;
              final marksText =
                  '${m.marksObtained % 1 == 0 ? m.marksObtained.toInt() : m.marksObtained.toStringAsFixed(1)} / ${m.maxMarks % 1 == 0 ? m.maxMarks.toInt() : m.maxMarks.toStringAsFixed(0)}';

              return pw.TableRow(
                decoration: pw.BoxDecoration(color: bg),
                children: [
                  _tableCell(
                    _pdfText(m.examName.isNotEmpty ? m.examName : m.examType),
                    alignLeft: true,
                  ),
                  _tableCell(_pdfText(m.subject), alignLeft: true, bold: true),
                  _tableCell(DateFormat('dd MMM yyyy').format(m.examDate)),
                  _tableCell(marksText, bold: true),
                  _tableCell('${pct.toStringAsFixed(1)}%'),
                  _tableCell(
                    '${_pdfText(m.grade)} (${passed ? 'Pass' : 'Fail'})',
                    bold: true,
                    color: passed ? _emerald : _danger,
                  ),
                ],
              );
            }),
          ],
        ),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
          decoration: pw.BoxDecoration(
            color: _emeraldLight,
            borderRadius: const pw.BorderRadius.only(
              bottomLeft: pw.Radius.circular(8),
              bottomRight: pw.Radius.circular(8),
            ),
            border: pw.Border.all(color: _border, width: 0.6),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'INTERNAL EXAM AVERAGE SCORE (${internalMarks.length} ${internalMarks.length == 1 ? 'Exam' : 'Exams'})',
                style: const pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _emerald,
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: PdfCommonUtils.sulookBorder),
                ),
                child: pw.Text(
                  internalAvgPct != null
                      ? '${internalAvgPct.toStringAsFixed(1)}%'
                      : 'N/A',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfCommonUtils.emeraldProgress,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildExternalQualificationsSection(
    List<MarkModel> externalMarks,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: const PdfColor(0.996, 0.988, 0.945),
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: _gold, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'External / Board Qualifications (Excluded from Internal Exam Average)',
            style: const pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _slateDark,
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Table(
            border: pw.TableBorder.all(color: _border, width: 0.4),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.8),
              2: pw.FlexColumnWidth(0.9),
              3: pw.FlexColumnWidth(1.2),
              4: pw.FlexColumnWidth(1.1),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(
                  color: PdfColor(0.97, 0.94, 0.82),
                ),
                children: [
                  _tableHeader('Qualification', alignLeft: true, textColor: _slateDark),
                  _tableHeader('Board / Institution', alignLeft: true, textColor: _slateDark),
                  _tableHeader('Year', textColor: _slateDark),
                  _tableHeader('Score / %', textColor: _slateDark),
                  _tableHeader('Result', textColor: _slateDark),
                ],
              ),
              ...externalMarks.map((q) {
                final String scoreText;
                if (q.totalMaxMarks > 0) {
                  scoreText =
                      '${q.totalMarks.toStringAsFixed(0)}/${q.totalMaxMarks.toStringAsFixed(0)} (${q.overallPercentage.toStringAsFixed(1)}%)';
                } else if (q.maxMarks > 0) {
                  scoreText =
                      '${q.marksObtained.toStringAsFixed(0)}/${q.maxMarks.toStringAsFixed(0)} (${q.percentage.toStringAsFixed(1)}%)';
                } else {
                  scoreText = '${q.overallPercentage.toStringAsFixed(1)}%';
                }
                return pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.white),
                  children: [
                    _tableCell(_pdfText(q.examName), alignLeft: true, bold: true),
                    _tableCell(
                      q.boardName.isNotEmpty ? _pdfText(q.boardName) : '-',
                      alignLeft: true,
                    ),
                    _tableCell(
                      q.yearOfPassing.isNotEmpty ? _pdfText(q.yearOfPassing) : '-',
                    ),
                    _tableCell(scoreText),
                    _tableCell(
                      q.overallResult.isNotEmpty
                          ? _pdfText(q.overallResult)
                          : _pdfText(q.overallGrade),
                      bold: true,
                    ),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  static String _fmtProjectDateKey(String key) {
    final parsed = StudentProjectModel.parseDateKey(key);
    if (parsed == null) return key.trim().isNotEmpty ? _pdfText(key) : '-';
    return DateFormat('dd MMM yyyy').format(parsed);
  }

  static pw.Widget _buildProjectsSection(List<StudentProjectModel> projects) {
    if (projects.isEmpty) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(11),
        decoration: pw.BoxDecoration(
          color: PdfCommonUtils.cardSurface,
          borderRadius: pw.BorderRadius.circular(10),
          border: pw.Border.all(color: PdfCommonUtils.cardBorder, width: 0.7),
        ),
        child: pw.Text(
          'No projects or assignments assigned yet',
          style: const pw.TextStyle(fontSize: 8.5, color: _slateMuted),
        ),
      );
    }

    final sorted = List<StudentProjectModel>.from(projects)
      ..sort((a, b) => b.assignedDate.compareTo(a.assignedDate));
    final evaluatedCount = sorted.where((p) => p.percentage != null).length;
    final avgPct = StudentProjectModel.calculateAveragePercent(sorted);

    String fmtScore(double v) => (v - v.truncateToDouble()).abs() < 0.01
        ? v.toStringAsFixed(0)
        : v.toStringAsFixed(1);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Table(
          border: pw.TableBorder.all(color: _border, width: 0.5),
          columnWidths: const {
            0: pw.FlexColumnWidth(2.4), // Project Name
            1: pw.FlexColumnWidth(1.15), // Assigned Date
            2: pw.FlexColumnWidth(1.15), // Due Date
            3: pw.FlexColumnWidth(0.95), // Status
            4: pw.FlexColumnWidth(1.05), // Marks / Max
            5: pw.FlexColumnWidth(0.9), // Percentage
          },
          children: [
            pw.TableRow(
              repeat: true,
              decoration: const pw.BoxDecoration(color: _emerald),
              children: [
                _tableHeader('Project Name', alignLeft: true),
                _tableHeader('Assigned Date'),
                _tableHeader('Due Date'),
                _tableHeader('Status'),
                _tableHeader('Marks / Max'),
                _tableHeader('Score %'),
              ],
            ),
            ...sorted.asMap().entries.map((entry) {
              final i = entry.key;
              final p = entry.value;
              final bg = i.isEven ? PdfColors.white : _emeraldTint;
              final pct = p.percentage;
              final marksText = p.marksObtained != null
                  ? '${fmtScore(p.marksObtained!)} / ${fmtScore(p.maxMarks)}'
                  : '-';
              final statusLabel = p.isOverdue ? 'Overdue' : p.status;
              final statusColor = p.isEvaluated
                  ? _emerald
                  : (p.isSubmitted
                      ? PdfCommonUtils.blueFg
                      : (p.isOverdue ? _danger : PdfCommonUtils.amberFg));

              return pw.TableRow(
                decoration: pw.BoxDecoration(color: bg),
                children: [
                  _tableCell(_pdfText(p.projectName), alignLeft: true, bold: true),
                  _tableCell(_fmtProjectDateKey(p.assignedDate)),
                  _tableCell(_fmtProjectDateKey(p.dueDate)),
                  _tableCell(statusLabel, bold: true, color: statusColor),
                  _tableCell(marksText, bold: p.marksObtained != null),
                  _tableCell(
                    pct != null ? '${pct.toStringAsFixed(1)}%' : '-',
                    bold: pct != null,
                  ),
                ],
              );
            }),
          ],
        ),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
          decoration: pw.BoxDecoration(
            color: _emeraldLight,
            borderRadius: const pw.BorderRadius.only(
              bottomLeft: pw.Radius.circular(8),
              bottomRight: pw.Radius.circular(8),
            ),
            border: pw.Border.all(color: _border, width: 0.6),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'PROJECT AVERAGE SCORE ($evaluatedCount / ${sorted.length} Evaluated)',
                style: const pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _emerald,
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: PdfCommonUtils.sulookBorder),
                ),
                child: pw.Text(
                  avgPct != null ? '${avgPct.toStringAsFixed(1)}%' : 'N/A',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfCommonUtils.emeraldProgress,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildAchievementsSection(
    List<StudentAchievement> achievements,
  ) {
    if (achievements.isEmpty) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(11),
        decoration: pw.BoxDecoration(
          color: PdfCommonUtils.cardSurface,
          borderRadius: pw.BorderRadius.circular(10),
          border: pw.Border.all(color: PdfCommonUtils.cardBorder, width: 0.7),
        ),
        child: pw.Text(
          'No formal awards recorded yet',
          style: const pw.TextStyle(fontSize: 8.5, color: _slateMuted),
        ),
      );
    }

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: pw.BoxDecoration(
        color: PdfCommonUtils.cardSurface,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: PdfCommonUtils.cardBorder, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < achievements.length; i++) ...[
            if (i > 0)
              pw.Container(
                margin: const pw.EdgeInsets.symmetric(vertical: 6),
                height: 0.5,
                color: PdfCommonUtils.cardBorder,
              ),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    _pdfText(achievements[i].achievementTitle),
                    style: const pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _slateDark,
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: _emeraldLight,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Text(
                    _pdfText(achievements[i].category),
                    style: const pw.TextStyle(
                      fontSize: 7.2,
                      fontWeight: pw.FontWeight.bold,
                      color: _emerald,
                    ),
                  ),
                ),
                if (achievements[i].yearOrDate.trim().isNotEmpty) ...[
                  pw.SizedBox(width: 6),
                  pw.Text(
                    _pdfText(achievements[i].yearOrDate),
                    style: const pw.TextStyle(
                      fontSize: 7.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _slateMuted,
                    ),
                  ),
                ],
              ],
            ),
            if (achievements[i].description.trim().isNotEmpty) ...[
              pw.SizedBox(height: 2),
              pw.Text(
                _pdfText(achievements[i].description),
                style: const pw.TextStyle(fontSize: 7.8, color: _slateMuted),
              ),
            ],
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildSignaturesBlock() {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 10),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          _buildSignatureSlot('Class Mudarris / Ustadh'),
          _buildSignatureSlot('Principal / Chief Mudarris'),
          _buildSignatureSlot('Parent / Guardian'),
        ],
      ),
    );
  }

  static pw.Widget _buildSignatureSlot(String title) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Container(width: 145, height: 0.8, color: _slateMuted),
        pw.SizedBox(height: 4),
        pw.Text(
          title,
          style: const pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: _slateDark,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildFooter(pw.Context context) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 5),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'AL FATAH INTEGRATED DARS | Masjidul Fatah, Pulamanthole',
            style: const pw.TextStyle(fontSize: 7, color: _slateMuted),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: _slateMuted,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _tableHeader(
    String text, {
    bool alignLeft = false,
    PdfColor textColor = PdfColors.white,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Align(
        alignment: alignLeft ? pw.Alignment.centerLeft : pw.Alignment.center,
        child: pw.Text(
          text,
          textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: textColor,
          ),
        ),
      ),
    );
  }

  static pw.Widget _tableCell(
    String text, {
    bool alignLeft = false,
    bool bold = false,
    PdfColor color = _slateDark,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.6),
      child: pw.Align(
        alignment: alignLeft ? pw.Alignment.centerLeft : pw.Alignment.center,
        child: pw.Text(
          text,
          textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color,
          ),
        ),
      ),
    );
  }
}
