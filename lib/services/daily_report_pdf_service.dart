import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/student_daily_report_model.dart';
import '../models/student_model.dart';
import '../models/student_weekly_sulook_model.dart';
import 'pdf_common_utils.dart';

enum DailyReportPdfMode { selectedDate, monthlySummary, weeklySulook }

class _MonthlyStudentCardData {
  final String studentId;
  final String rollNumber;
  final String studentName;
  final String batchName;
  final PdfActivitySulookSummary summary;

  const _MonthlyStudentCardData({
    required this.studentId,
    required this.rollNumber,
    required this.studentName,
    required this.batchName,
    required this.summary,
  });
}

/// PDF report generator for Admin & Teacher Daily Report / Weekly Sulook sheets.
class DailyReportPdfService {
  DailyReportPdfService._();

  static String buildFileName({
    required DailyReportPdfMode mode,
    required DateTime selectedDate,
    required DateTime selectedWeekEnd,
    String? batchName,
  }) {
    final batchPart = (batchName != null &&
            batchName.trim().isNotEmpty &&
            batchName != 'All Active Batches')
        ? '_${PdfCommonUtils.safeFileSlug(batchName)}'
        : '';

    switch (mode) {
      case DailyReportPdfMode.selectedDate:
        final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
        return 'Daily_Report_$dateStr$batchPart.pdf';
      case DailyReportPdfMode.monthlySummary:
        final monthStr = DateFormat('yyyy-MM').format(selectedDate);
        return 'Daily_Report_Monthly_$monthStr$batchPart.pdf';
      case DailyReportPdfMode.weeklySulook:
        final weekStr = DateFormat('yyyy-MM-dd').format(selectedWeekEnd);
        return 'Weekly_Sulook_$weekStr$batchPart.pdf';
    }
  }

  static PdfPageFormat pageFormatFor(DailyReportPdfMode mode) {
    return mode == DailyReportPdfMode.selectedDate
        ? PdfPageFormat.a4.landscape
        : PdfPageFormat.a4;
  }

  static int _compareRollThenName(
    String rollA,
    String nameA,
    String rollB,
    String nameB,
  ) {
    return StudentModel.compareRollStrings(rollA, nameA, rollB, nameB);
  }

  static PdfColor _statusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'done':
        return PdfCommonUtils.emerald;
      case 'partial':
        return PdfCommonUtils.amberFg;
      case 'medical':
        return PdfCommonUtils.blueFg;
      case 'absent':
        return PdfCommonUtils.danger;
      default:
        return PdfCommonUtils.slateMuted;
    }
  }

  static PdfColor? _statusBg(String? status) {
    switch (status?.toLowerCase()) {
      case 'done':
        return PdfCommonUtils.emeraldLight;
      case 'partial':
        return PdfCommonUtils.amberBg;
      case 'medical':
        return PdfCommonUtils.blueBg;
      case 'absent':
        return PdfCommonUtils.dangerBg;
      default:
        return null;
    }
  }

  static String _conductGrade(double score) {
    if (score >= 90) return 'Excellent Conduct';
    if (score >= 75) return 'Very Good';
    if (score >= 60) return 'Good';
    return 'Needs Attention';
  }

  /// Generates Selected Date Daily Activity + Weekly Sulook Landscape PDF.
  static Future<Uint8List> generateSelectedDatePdf({
    required DateTime selectedDate,
    required DateTime selectedWeekEnd,
    required String batchName,
    required List<StudentDailyReportModel> dailyReports,
    required List<StudentWeeklySulookModel> weekSulookReports,
  }) async {
    final logo = await PdfCommonUtils.loadInstitutionEmblem();
    final generatedOn =
        DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    final dateDisplay = DateFormat('EEE, dd MMM yyyy').format(selectedDate);
    final weekStart = selectedWeekEnd.subtract(const Duration(days: 6));
    final weekRangeDisplay =
        '${DateFormat('dd MMM').format(weekStart)} - ${DateFormat('dd MMM yyyy').format(selectedWeekEnd)}';

    final sortedDaily = List<StudentDailyReportModel>.from(dailyReports)
      ..sort((a, b) => _compareRollThenName(
            a.rollNumber,
            a.studentName,
            b.rollNumber,
            b.studentName,
          ));

    final weeklyByStudent = <String, StudentWeeklySulookModel>{
      for (final w in weekSulookReports) w.studentId: w,
    };

    final totalStudents = sortedDaily.length;
    final recordedClassAvgs =
        sortedDaily.map((r) => r.classAverage).whereType<double>().toList();
    final avgDailyClass = recordedClassAvgs.isNotEmpty
        ? recordedClassAvgs.reduce((a, b) => a + b) / recordedClassAvgs.length
        : null;
    final jamathRecorded = sortedDaily.where((r) => r.hasJamath).length;
    final jamathDone = sortedDaily
        .where((r) => (r.jamath ?? '').toLowerCase() == 'done')
        .length;

    final sulookScores = sortedDaily
        .map((r) => weeklyByStudent[r.studentId]?.sulookScore)
        .whereType<double>()
        .toList();
    final avgSulook = sulookScores.isNotEmpty
        ? sulookScores.reduce((a, b) => a + b) / sulookScores.length
        : null;

    final pdf = pw.Document(
      title: 'Daily Activity & Weekly Sulook Report - $dateDisplay',
      author: 'AL FATAH INTEGRATED DARS',
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.fromLTRB(20, 18, 20, 18),
        header: (context) => PdfCommonUtils.buildInstitutionHeader(
          logoImage: logo,
          reportTitle: 'DAILY ACTIVITY & WEEKLY SULOOK REPORT',
          badgeLabel: 'Report Date',
          badgeValue: DateFormat('dd MMM yyyy').format(selectedDate),
          metadataLine:
              'Batch: $batchName | Date: $dateDisplay | Weekly Sulook Window: $weekRangeDisplay',
          generatedOn: generatedOn,
          compact: context.pageNumber > 1,
        ),
        footer: (context) =>
            PdfCommonUtils.buildFooter(context, generatedOn: generatedOn),
        build: (context) => [
          pw.Row(
            children: [
              PdfCommonUtils.buildStatTile(
                'Reported Students',
                '$totalStudents',
                highlight: true,
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                "Jama'th Done",
                jamathRecorded > 0
                    ? '$jamathDone / $jamathRecorded'
                    : 'Not Recorded',
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Daily Class Avg (%)',
                avgDailyClass != null
                    ? '${avgDailyClass.toStringAsFixed(1)}%'
                    : 'N/A',
                highlight: true,
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Weekly Sulook Avg (/100)',
                avgSulook != null ? avgSulook.toStringAsFixed(1) : 'N/A',
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Table(
            border: pw.TableBorder.all(color: PdfCommonUtils.border, width: 0.45),
            columnWidths: const {
              0: pw.FixedColumnWidth(38), // Roll No
              1: pw.FlexColumnWidth(2.1), // Student Name
              2: pw.FixedColumnWidth(54), // Jama'th
              3: pw.FixedColumnWidth(62), // Haddad & Thasbeeh
              4: pw.FixedColumnWidth(54), // Qira'th
              5: pw.FixedColumnWidth(46), // Active
              6: pw.FixedColumnWidth(50), // Discipline
              7: pw.FixedColumnWidth(54), // Prev Lesson
              8: pw.FixedColumnWidth(50), // Daily Avg
              9: pw.FixedColumnWidth(52), // Sulook
              10: pw.FlexColumnWidth(1.9), // Remarks
            },
            defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfCommonUtils.emerald),
                children: [
                  PdfCommonUtils.buildTableHeader('Roll'),
                  PdfCommonUtils.buildTableHeader('Student Name', alignLeft: true),
                  PdfCommonUtils.buildTableHeader("Jama'th"),
                  PdfCommonUtils.buildTableHeader('Haddad &\nThasbeeh'),
                  PdfCommonUtils.buildTableHeader("Qira'th"),
                  PdfCommonUtils.buildTableHeader('Active\n(/100)'),
                  PdfCommonUtils.buildTableHeader('Discip.\n(/100)'),
                  PdfCommonUtils.buildTableHeader('Prev.\n(/100)'),
                  PdfCommonUtils.buildTableHeader('Daily\nAvg %'),
                  PdfCommonUtils.buildTableHeader('Sulook\n(/100)'),
                  PdfCommonUtils.buildTableHeader('Remarks', alignLeft: true),
                ],
              ),
              ...sortedDaily.asMap().entries.map((entry) {
                final r = entry.value;
                final w = weeklyByStudent[r.studentId];
                final bg = entry.key % 2 == 0
                    ? PdfColors.white
                    : PdfCommonUtils.emeraldTint;
                final combinedNotes = <String>[
                  if (r.remarks.isNotEmpty) r.remarks,
                  if (w != null && w.remarks.isNotEmpty)
                    'Sulook: ${w.remarks}',
                ].join(' | ');

                return pw.TableRow(
                  decoration: pw.BoxDecoration(color: bg),
                  children: [
                    PdfCommonUtils.buildTableCell(
                      r.rollNumber.isNotEmpty ? r.rollNumber : '-',
                      bold: true,
                    ),
                    PdfCommonUtils.buildTableCell(
                      batchName == 'All Active Batches' && r.batchName.isNotEmpty
                          ? '${r.studentName} (${r.batchName})'
                          : r.studentName,
                      alignLeft: true,
                      bold: true,
                    ),
                    PdfCommonUtils.buildTableCell(
                      r.jamath ?? 'Not Recorded',
                      bold: r.hasJamath,
                      fontSize: r.hasJamath ? 7.8 : 6.4,
                      color: _statusColor(r.jamath),
                      backgroundColor: _statusBg(r.jamath),
                    ),
                    PdfCommonUtils.buildTableCell(
                      r.haddadThasbeeh ?? 'Not Recorded',
                      bold: r.hasHaddad,
                      fontSize: r.hasHaddad ? 7.8 : 6.4,
                      color: _statusColor(r.haddadThasbeeh),
                      backgroundColor: _statusBg(r.haddadThasbeeh),
                    ),
                    PdfCommonUtils.buildTableCell(
                      r.qirath ?? 'Not Recorded',
                      bold: r.hasQirath,
                      fontSize: r.hasQirath ? 7.8 : 6.4,
                      color: _statusColor(r.qirath),
                      backgroundColor: _statusBg(r.qirath),
                    ),
                    PdfCommonUtils.buildTableCell(
                      r.classActive != null
                          ? ReportParseUtils.formatScore(r.classActive!)
                          : 'Not Recorded',
                      fontSize: r.classActive != null ? 7.8 : 6.2,
                      color: r.classActive != null
                          ? PdfCommonUtils.slateDark
                          : PdfCommonUtils.slateMuted,
                    ),
                    PdfCommonUtils.buildTableCell(
                      r.classDiscipline != null
                          ? ReportParseUtils.formatScore(r.classDiscipline!)
                          : 'Not Recorded',
                      fontSize: r.classDiscipline != null ? 7.8 : 6.2,
                      color: r.classDiscipline != null
                          ? PdfCommonUtils.slateDark
                          : PdfCommonUtils.slateMuted,
                    ),
                    PdfCommonUtils.buildTableCell(
                      r.classPreviousLesson != null
                          ? ReportParseUtils.formatScore(r.classPreviousLesson!)
                          : 'Not Recorded',
                      fontSize: r.classPreviousLesson != null ? 7.8 : 6.2,
                      color: r.classPreviousLesson != null
                          ? PdfCommonUtils.slateDark
                          : PdfCommonUtils.slateMuted,
                    ),
                    PdfCommonUtils.buildTableCell(
                      r.classAverage != null
                          ? '${r.classAverage!.toStringAsFixed(1)}%'
                          : 'Not Recorded',
                      bold: r.classAverage != null,
                      fontSize: r.classAverage != null ? 7.8 : 6.2,
                      color: r.classAverage != null
                          ? PdfCommonUtils.emerald
                          : PdfCommonUtils.slateMuted,
                    ),
                    PdfCommonUtils.buildTableCell(
                      w != null
                          ? ReportParseUtils.formatScore(w.sulookScore)
                          : '-',
                      bold: w != null,
                      color: w != null
                          ? PdfCommonUtils.emerald
                          : PdfCommonUtils.slateMuted,
                    ),
                    PdfCommonUtils.buildTableCell(
                      combinedNotes.isNotEmpty ? combinedNotes : '-',
                      alignLeft: true,
                      fontSize: 7.2,
                    ),
                  ],
                );
              }),
            ],
          ),
          PdfCommonUtils.buildSignaturesBlock(const [
            'Class Mudarris / Admin Signature',
            'Principal / Chief Mudarris Signature',
          ]),
        ],
      ),
    );

    return pdf.save();
  }

  /// Generates Selected Month Summary PDF aggregating daily & Sulook reports
  /// using visual rounded progress-bar cards matching the in-app UI.
  static Future<Uint8List> generateMonthlySummaryPdf({
    required DateTime month,
    required String batchName,
    required List<StudentDailyReportModel> monthDailyReports,
    required List<StudentWeeklySulookModel> monthSulookReports,
  }) async {
    final logo = await PdfCommonUtils.loadInstitutionEmblem();
    final generatedOn =
        DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    final monthDisplay = DateFormat('MMMM yyyy').format(month);

    final dailyByStudent = <String, List<StudentDailyReportModel>>{};
    for (final r in monthDailyReports) {
      dailyByStudent.putIfAbsent(r.studentId, () => []).add(r);
    }
    final weeklyByStudent = <String, List<StudentWeeklySulookModel>>{};
    for (final w in monthSulookReports) {
      weeklyByStudent.putIfAbsent(w.studentId, () => []).add(w);
    }

    final allStudentIds = <String>{
      ...dailyByStudent.keys,
      ...weeklyByStudent.keys,
    };

    final studentCards = <_MonthlyStudentCardData>[];
    for (final sid in allStudentIds) {
      final dList = dailyByStudent[sid] ?? const [];
      final wList = weeklyByStudent[sid] ?? const [];
      final sampleDaily = dList.isNotEmpty ? dList.first : null;
      final sampleWeekly = wList.isNotEmpty ? wList.first : null;
      final roll = sampleDaily?.rollNumber.isNotEmpty == true
          ? sampleDaily!.rollNumber
          : (sampleWeekly?.rollNumber ?? '');
      final name = sampleDaily?.studentName.isNotEmpty == true
          ? sampleDaily!.studentName
          : (sampleWeekly?.studentName ?? 'Student');
      final sBatch = sampleDaily?.batchName.isNotEmpty == true
          ? sampleDaily!.batchName
          : (sampleWeekly?.batchName ?? '');

      studentCards.add(
        _MonthlyStudentCardData(
          studentId: sid,
          rollNumber: roll,
          studentName: name,
          batchName: sBatch,
          summary: PdfActivitySulookSummary.fromReports(
            dailyReports: dList,
            weeklySulook: wList,
          ),
        ),
      );
    }

    studentCards.sort(
      (a, b) => _compareRollThenName(
        a.rollNumber,
        a.studentName,
        b.rollNumber,
        b.studentName,
      ),
    );

    final batchSummary = PdfActivitySulookSummary.fromReports(
      dailyReports: monthDailyReports,
      weeklySulook: monthSulookReports,
    );

    final pdf = pw.Document(
      title: 'Monthly Daily Activity & Sulook Summary - $monthDisplay',
      author: 'AL FATAH INTEGRATED DARS',
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(22, 20, 22, 20),
        header: (context) => PdfCommonUtils.buildInstitutionHeader(
          logoImage: logo,
          reportTitle: 'DAILY ACTIVITY & WEEKLY SULOOK REPORT (MONTHLY SUMMARY)',
          badgeLabel: 'Month',
          badgeValue: monthDisplay,
          metadataLine:
              'Batch: $batchName | Month: $monthDisplay | Scoring: Done 100%, Partial 50%, Absent 0%, Medical Excused',
          generatedOn: generatedOn,
          compact: context.pageNumber > 1,
        ),
        footer: (context) =>
            PdfCommonUtils.buildFooter(context, generatedOn: generatedOn),
        build: (context) => [
          pw.Row(
            children: [
              PdfCommonUtils.buildStatTile(
                'Students Evaluated',
                '${studentCards.length}',
                highlight: true,
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Total Daily Logs',
                '${monthDailyReports.length}',
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Monthly Class Avg (%)',
                batchSummary.combinedClassAvg != null
                    ? '${batchSummary.combinedClassAvg!.toStringAsFixed(1)}%'
                    : 'N/A',
                highlight: true,
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Monthly Sulook Avg (%)',
                batchSummary.sulookAvg != null
                    ? '${batchSummary.sulookAvg!.toStringAsFixed(1)}%'
                    : 'N/A',
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          if (studentCards.isEmpty) ...[
            ...PdfCommonUtils.buildActivitySulookCards(
              summary: batchSummary,
              isMonthly: true,
              sideBySideTopCards: false,
              emptyMessage:
                  'No Daily Activity or Weekly Sulook evaluations recorded for $monthDisplay.',
            ),
          ] else if (studentCards.length == 1) ...[
            _buildMonthlySectionTitle(
              'MONTHLY ACTIVITY & SULOOK REPORT - ${studentCards.first.studentName.toUpperCase()}',
            ),
            pw.SizedBox(height: 6),
            _buildStudentIdentityBanner(
              studentCards.first,
              showBatchTag: batchName == 'All Active Batches',
            ),
            pw.SizedBox(height: 8),
            ...PdfCommonUtils.buildActivitySulookCards(
              summary: studentCards.first.summary,
              isMonthly: true,
              sideBySideTopCards: false,
              showWeeklyRemarks: true,
              emptyMessage:
                  'No Daily Activity or Weekly Sulook evaluations recorded for $monthDisplay.',
            ),
          ] else ...[
            _buildMonthlySectionTitle(
              '1. BATCH MONTHLY ACTIVITY & SULOOK OVERVIEW ($monthDisplay)',
            ),
            pw.SizedBox(height: 6),
            ...PdfCommonUtils.buildActivitySulookCards(
              summary: batchSummary,
              isMonthly: true,
              sideBySideTopCards: false,
              showWeeklyRemarks: false,
              emptyMessage:
                  'No Daily Activity or Weekly Sulook evaluations recorded for $monthDisplay.',
            ),
            pw.SizedBox(height: 14),
            _buildMonthlySectionTitle(
              '2. INDIVIDUAL STUDENT MONTHLY PROGRESS CARDS (${studentCards.length} Students)',
            ),
            pw.SizedBox(height: 8),
            for (final student in studentCards)
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 10),
                padding: const pw.EdgeInsets.all(9),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(10),
                  border: pw.Border.all(
                    color: PdfCommonUtils.cardBorder,
                    width: 0.9,
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    _buildStudentIdentityBanner(
                      student,
                      showBatchTag: batchName == 'All Active Batches',
                    ),
                    pw.SizedBox(height: 7),
                    ...PdfCommonUtils.buildActivitySulookCards(
                      summary: student.summary,
                      isMonthly: true,
                      sideBySideTopCards: true,
                      showWeeklyRemarks: true,
                      emptyMessage:
                          'No logs recorded for ${student.studentName} in $monthDisplay.',
                    ),
                  ],
                ),
              ),
          ],
          PdfCommonUtils.buildSignaturesBlock(const [
            'Class Mudarris / Admin Signature',
            'Principal / Chief Mudarris Signature',
          ]),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildMonthlySectionTitle(String title) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
      decoration: const pw.BoxDecoration(
        color: PdfCommonUtils.emeraldLight,
        border: pw.Border(
          left: pw.BorderSide(color: PdfCommonUtils.emerald, width: 3),
        ),
      ),
      child: pw.Text(
        PdfCommonUtils.safeText(title),
        style: const pw.TextStyle(
          fontSize: 9.2,
          fontWeight: pw.FontWeight.bold,
          color: PdfCommonUtils.emerald,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  static pw.Widget _buildStudentIdentityBanner(
    _MonthlyStudentCardData student, {
    required bool showBatchTag,
  }) {
    final rollLabel = student.rollNumber.isNotEmpty
        ? 'ROLL ${student.rollNumber}'
        : 'STUDENT';
    final nameLabel = showBatchTag && student.batchName.isNotEmpty
        ? '${student.studentName} (${student.batchName})'
        : student.studentName;
    final avgText = student.summary.combinedClassAvg != null
        ? 'Class Avg ${student.summary.combinedClassAvg!.toStringAsFixed(1)}%'
        : 'Class Avg -';

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
      decoration: pw.BoxDecoration(
        color: PdfCommonUtils.sulookBg,
        borderRadius: pw.BorderRadius.circular(7),
        border: pw.Border.all(color: PdfCommonUtils.sulookBorder, width: 0.6),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            child: pw.Row(
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfCommonUtils.emeraldProgress,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    PdfCommonUtils.safeText(rollLabel),
                    style: const pw.TextStyle(
                      fontSize: 7.2,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                ),
                pw.SizedBox(width: 7),
                pw.Expanded(
                  child: pw.Text(
                    PdfCommonUtils.safeText(nameLabel).toUpperCase(),
                    style: const pw.TextStyle(
                      fontSize: 9.2,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfCommonUtils.slateDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 8),
          PdfCommonUtils.buildDotTextLine(
            [
              '${student.summary.daysLogged} ${student.summary.daysLogged == 1 ? 'Day' : 'Days'} Logged',
              avgText,
            ],
            fontSize: 7.5,
            bold: true,
            color: PdfCommonUtils.emeraldProgress,
          ),
        ],
      ),
    );
  }

  /// Generates Dedicated Weekly Sulook Evaluation PDF (Portrait A4).
  static Future<Uint8List> generateWeeklySulookPdf({
    required DateTime weekEndDate,
    required String batchName,
    required List<StudentWeeklySulookModel> weeklyReports,
  }) async {
    final logo = await PdfCommonUtils.loadInstitutionEmblem();
    final generatedOn =
        DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    final weekStart = weekEndDate.subtract(const Duration(days: 6));
    final weekRange =
        '${DateFormat('dd MMM').format(weekStart)} - ${DateFormat('dd MMM yyyy').format(weekEndDate)}';

    final sorted = List<StudentWeeklySulookModel>.from(weeklyReports)
      ..sort((a, b) => _compareRollThenName(
            a.rollNumber,
            a.studentName,
            b.rollNumber,
            b.studentName,
          ));

    final count = sorted.length;
    final avg = count > 0
        ? sorted.fold<double>(0.0, (acc, w) => acc + w.sulookScore) / count
        : null;
    final highest = count > 0
        ? sorted.map((w) => w.sulookScore).reduce((a, b) => a > b ? a : b)
        : null;

    final pdf = pw.Document(
      title: 'Weekly Sulook Evaluation Report - $weekRange',
      author: 'AL FATAH INTEGRATED DARS',
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(24, 22, 24, 22),
        header: (context) => PdfCommonUtils.buildInstitutionHeader(
          logoImage: logo,
          reportTitle: 'WEEKLY SULOOK EVALUATION REPORT',
          badgeLabel: 'Week Period',
          badgeValue: weekRange,
          metadataLine: 'Batch: $batchName | Week Period: $weekRange',
          generatedOn: generatedOn,
          compact: context.pageNumber > 1,
        ),
        footer: (context) =>
            PdfCommonUtils.buildFooter(context, generatedOn: generatedOn),
        build: (context) => [
          pw.Row(
            children: [
              PdfCommonUtils.buildStatTile(
                'Students Evaluated',
                '$count',
                highlight: true,
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Highest Score',
                highest != null
                    ? '${ReportParseUtils.formatScore(highest)} / 100'
                    : 'N/A',
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Weekly Sulook Avg',
                avg != null ? '${avg.toStringAsFixed(1)}%' : 'N/A',
                highlight: true,
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Table(
            border: pw.TableBorder.all(color: PdfCommonUtils.border, width: 0.45),
            columnWidths: const {
              0: pw.FixedColumnWidth(28),
              1: pw.FixedColumnWidth(46),
              2: pw.FlexColumnWidth(2.0),
              3: pw.FlexColumnWidth(1.2),
              4: pw.FixedColumnWidth(58),
              5: pw.FlexColumnWidth(1.3),
              6: pw.FlexColumnWidth(2.0),
            },
            defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfCommonUtils.emerald),
                children: [
                  PdfCommonUtils.buildTableHeader('#'),
                  PdfCommonUtils.buildTableHeader('Roll No'),
                  PdfCommonUtils.buildTableHeader('Student Name', alignLeft: true),
                  PdfCommonUtils.buildTableHeader('Batch', alignLeft: true),
                  PdfCommonUtils.buildTableHeader('Sulook\n(/100)'),
                  PdfCommonUtils.buildTableHeader('Conduct'),
                  PdfCommonUtils.buildTableHeader('Remarks', alignLeft: true),
                ],
              ),
              ...sorted.asMap().entries.map((entry) {
                final idx = entry.key;
                final w = entry.value;
                final bg = idx % 2 == 0
                    ? PdfColors.white
                    : PdfCommonUtils.emeraldTint;
                return pw.TableRow(
                  decoration: pw.BoxDecoration(color: bg),
                  children: [
                    PdfCommonUtils.buildTableCell('${idx + 1}'),
                    PdfCommonUtils.buildTableCell(
                      w.rollNumber.isNotEmpty ? w.rollNumber : '-',
                      bold: true,
                    ),
                    PdfCommonUtils.buildTableCell(
                      w.studentName,
                      alignLeft: true,
                      bold: true,
                    ),
                    PdfCommonUtils.buildTableCell(
                      w.batchName.isNotEmpty ? w.batchName : '-',
                      alignLeft: true,
                    ),
                    PdfCommonUtils.buildTableCell(
                      '${ReportParseUtils.formatScore(w.sulookScore)} / 100',
                      bold: true,
                      color: PdfCommonUtils.emerald,
                    ),
                    PdfCommonUtils.buildTableCell(
                      _conductGrade(w.sulookScore),
                      bold: true,
                    ),
                    PdfCommonUtils.buildTableCell(
                      w.remarks.isNotEmpty ? w.remarks : '-',
                      alignLeft: true,
                      fontSize: 7.4,
                    ),
                  ],
                );
              }),
            ],
          ),
          PdfCommonUtils.buildSignaturesBlock(const [
            'Class Mudarris / Admin Signature',
            'Principal / Chief Mudarris Signature',
          ]),
        ],
      ),
    );

    return pdf.save();
  }
}
