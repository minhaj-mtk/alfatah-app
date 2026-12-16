import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/mark_model.dart';
import '../models/student_model.dart';
import '../providers/mark_provider.dart';
import 'pdf_common_utils.dart';

enum BatchMarksSortMode { byRank, byRollNo }

/// Normalized row used for Batch & Audit Examination Mark Sheet PDFs.
class BatchMarkPdfRow {
  final String rollNo;
  final String studentName;
  final String subject;
  final String examName;
  final DateTime examDate;
  final double marksObtained;
  final double maxMarks;
  final double percentage;
  final String grade;
  final bool passed;
  final bool isPending;

  const BatchMarkPdfRow({
    required this.rollNo,
    required this.studentName,
    required this.subject,
    required this.examName,
    required this.examDate,
    required this.marksObtained,
    required this.maxMarks,
    required this.percentage,
    required this.grade,
    required this.passed,
    this.isPending = false,
  });
}

class _RankedBatchRow {
  final int? rank;
  final BatchMarkPdfRow row;

  const _RankedBatchRow({required this.rank, required this.row});
}

/// PDF generator for Admin & Teacher Exam Result Sheets (By Batch, Audit, and
/// Single Student Mark Cards).
class MarksPdfService {
  MarksPdfService._();

  static String buildBatchFileName({
    required String batchName,
    required String examName,
  }) {
    final batchSlug = PdfCommonUtils.safeFileSlug(
      batchName.isNotEmpty ? batchName : 'All_Batches',
      fallback: 'Batch',
    );
    final examSlug = PdfCommonUtils.safeFileSlug(
      examName.isNotEmpty ? examName : 'Exam',
      fallback: 'Exam',
    );
    return 'Exam_Marks_${batchSlug}_$examSlug.pdf';
  }

  static String buildSingleStudentFileName({
    required StudentModel student,
    required String examLabel,
  }) {
    final nameSlug = PdfCommonUtils.safeFileSlug(
      student.name.isNotEmpty ? student.name : 'Student',
      fallback: 'Student',
    );
    final examSlug = PdfCommonUtils.safeFileSlug(
      examLabel.isNotEmpty ? examLabel : 'Mark_Card',
      fallback: 'Mark_Card',
    );
    return 'Exam_Marks_${nameSlug}_$examSlug.pdf';
  }

  static int _compareRoll(
    String rollA,
    String nameA,
    String rollB,
    String nameB,
  ) {
    return StudentModel.compareRollStrings(rollA, nameA, rollB, nameB);
  }

  static bool _isPassedGrade(double percentage, String grade) {
    final g = grade.trim().toUpperCase();
    return percentage >= 30.0 && g != 'E' && g != 'F';
  }

  static List<BatchMarkPdfRow> fromBatchEntries(
    List<StudentMarkEntry> entries, {
    required String subject,
    required String examName,
    required DateTime examDate,
  }) {
    return entries.map((e) {
      final hasEntered = e.marksController.text.trim().isNotEmpty ||
          (e.existingMarkId != null && e.existingMarkId!.isNotEmpty);
      final pct = e.maxMarks > 0 ? (e.marksObtained / e.maxMarks) * 100.0 : 0.0;
      return BatchMarkPdfRow(
        rollNo: e.student.rollNumber,
        studentName: e.student.name,
        subject: subject,
        examName: examName,
        examDate: examDate,
        marksObtained: e.marksObtained,
        maxMarks: e.maxMarks,
        percentage: pct,
        grade: e.grade,
        passed: _isPassedGrade(pct, e.grade),
        isPending: !hasEntered,
      );
    }).toList();
  }

  static List<BatchMarkPdfRow> fromExternalBatchEntries(
    List<BatchStudentMarksheetEntry> entries, {
    required String examName,
    required DateTime examDate,
  }) {
    return entries.map((e) {
      final hasAnyMark = e.subjectEntries
          .any((s) => s.marksController.text.trim().isNotEmpty);
      return BatchMarkPdfRow(
        rollNo: e.student.rollNumber,
        studentName: e.student.name,
        subject: 'Multiple Subjects',
        examName: examName,
        examDate: examDate,
        marksObtained: e.totalObtained,
        maxMarks: e.totalMax,
        percentage: e.percentage,
        grade: e.overallGrade,
        passed: e.overallResult.toLowerCase() == 'passed' ||
            _isPassedGrade(e.percentage, e.overallGrade),
        isPending: !hasAnyMark,
      );
    }).toList();
  }

  static List<BatchMarkPdfRow> fromAuditMarks(List<MarkModel> marks) {
    return marks.map((m) {
      final pct = m.effectivePercentage;
      final obtained = m.isExternal && m.totalMaxMarks > 0
          ? m.totalMarks
          : m.marksObtained;
      final max = m.isExternal && m.totalMaxMarks > 0
          ? m.totalMaxMarks
          : m.maxMarks;
      final grade = m.isExternal && m.overallGrade.isNotEmpty
          ? m.overallGrade
          : m.grade;
      return BatchMarkPdfRow(
        rollNo: m.rollNo,
        studentName: m.studentName,
        subject: m.subject,
        examName: m.examName.isNotEmpty ? m.examName : m.examType,
        examDate: m.examDate,
        marksObtained: obtained,
        maxMarks: max,
        percentage: pct,
        grade: grade,
        passed: m.isExternal
            ? (m.overallResult.isNotEmpty
                ? m.overallResult.toLowerCase() == 'passed'
                : _isPassedGrade(pct, grade))
            : _isPassedGrade(pct, grade),
      );
    }).toList();
  }

  static String _fmtNum(double v) =>
      v.truncateToDouble() == v ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// Generates official A4 Batch / Audit Examination Mark Sheet PDF.
  static Future<Uint8List> generateBatchMarksPdf({
    required String examCategoryLabel,
    required String examName,
    required String subjectName,
    required String batchName,
    required DateTime examDate,
    required String maxMarksLabel,
    required List<BatchMarkPdfRow> rows,
    required BatchMarksSortMode sortMode,
    bool includeSubjectColumn = false,
  }) async {
    final logo = await PdfCommonUtils.loadInstitutionEmblem();
    final generatedOn =
        DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    final examDateStr = DateFormat('dd MMM yyyy').format(examDate);

    // Compute competition ranks on evaluated rows ordered by percentage desc
    final evaluated = rows.where((r) => !r.isPending).toList()
      ..sort((a, b) {
        final pCmp = b.percentage.compareTo(a.percentage);
        if (pCmp != 0) return pCmp;
        final mCmp = b.marksObtained.compareTo(a.marksObtained);
        if (mCmp != 0) return mCmp;
        return _compareRoll(a.rollNo, a.studentName, b.rollNo, b.studentName);
      });

    final rankByRow = <BatchMarkPdfRow, int>{};
    double? lastPct;
    int currentRank = 0;
    for (int i = 0; i < evaluated.length; i++) {
      final item = evaluated[i];
      if (lastPct == null || (item.percentage - lastPct).abs() > 0.0001) {
        currentRank = i + 1;
        lastPct = item.percentage;
      }
      rankByRow[item] = currentRank;
    }

    final rankedRows = rows
        .map((r) => _RankedBatchRow(rank: rankByRow[r], row: r))
        .toList();

    rankedRows.sort((a, b) {
      if (sortMode == BatchMarksSortMode.byRank) {
        if (a.rank != null && b.rank != null) {
          final rCmp = a.rank!.compareTo(b.rank!);
          if (rCmp != 0) return rCmp;
        } else if (a.rank != null) {
          return -1;
        } else if (b.rank != null) {
          return 1;
        }
      }
      return _compareRoll(
        a.row.rollNo,
        a.row.studentName,
        b.row.rollNo,
        b.row.studentName,
      );
    });

    final totalEvaluated = evaluated.length;
    final highestMark = evaluated.isNotEmpty
        ? evaluated.map((r) => r.marksObtained).reduce((a, b) => a > b ? a : b)
        : null;
    final highestMax = evaluated.isNotEmpty
        ? evaluated
            .firstWhere((r) => r.marksObtained == highestMark)
            .maxMarks
        : null;
    final classAvgPct = evaluated.isNotEmpty
        ? evaluated.fold<double>(0.0, (acc, r) => acc + r.percentage) /
            evaluated.length
        : null;
    final passedCount = evaluated.where((r) => r.passed).length;
    final passRatePct =
        evaluated.isNotEmpty ? (passedCount / evaluated.length) * 100.0 : null;

    final pdf = pw.Document(
      title: 'Examination Mark Sheet - $batchName - $examName',
      author: 'AL FATAH INTEGRATED DARS',
    );

    final colWidths = includeSubjectColumn
        ? const <int, pw.TableColumnWidth>{
            0: pw.FixedColumnWidth(34), // Rank
            1: pw.FixedColumnWidth(46), // Roll
            2: pw.FlexColumnWidth(2.0), // Name
            3: pw.FlexColumnWidth(1.4), // Subject
            4: pw.FixedColumnWidth(48), // Marks
            5: pw.FixedColumnWidth(44), // Max
            6: pw.FixedColumnWidth(50), // %
            7: pw.FixedColumnWidth(66), // Grade/Status
          }
        : const <int, pw.TableColumnWidth>{
            0: pw.FixedColumnWidth(36), // Rank
            1: pw.FixedColumnWidth(50), // Roll
            2: pw.FlexColumnWidth(2.6), // Name
            3: pw.FixedColumnWidth(62), // Marks
            4: pw.FixedColumnWidth(54), // Max
            5: pw.FixedColumnWidth(58), // %
            6: pw.FixedColumnWidth(76), // Grade/Status
          };

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(24, 22, 24, 22),
        header: (context) => PdfCommonUtils.buildInstitutionHeader(
          logoImage: logo,
          reportTitle: 'EXAMINATION MARK SHEET ($examCategoryLabel)',
          badgeLabel: 'Exam',
          badgeValue: examName,
          metadataLine:
              'Batch: $batchName | Subject: $subjectName | Date: $examDateStr | Max Marks: $maxMarksLabel | Sort: ${sortMode == BatchMarksSortMode.byRank ? 'Rank' : 'Roll No'}',
          generatedOn: generatedOn,
          compact: context.pageNumber > 1,
        ),
        footer: (context) =>
            PdfCommonUtils.buildFooter(context, generatedOn: generatedOn),
        build: (context) => [
          pw.Row(
            children: [
              PdfCommonUtils.buildStatTile(
                'Total Evaluated',
                '$totalEvaluated / ${rows.length}',
                highlight: true,
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Highest Score',
                highestMark != null
                    ? '${_fmtNum(highestMark)}${highestMax != null ? ' / ${_fmtNum(highestMax)}' : ''}'
                    : 'N/A',
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Class Average %',
                classAvgPct != null
                    ? '${classAvgPct.toStringAsFixed(1)}%'
                    : 'N/A',
                highlight: true,
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Pass Rate',
                passRatePct != null
                    ? '${passRatePct.toStringAsFixed(0)}% ($passedCount/$totalEvaluated)'
                    : 'N/A',
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Table(
            border: pw.TableBorder.all(color: PdfCommonUtils.border, width: 0.45),
            columnWidths: colWidths,
            defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfCommonUtils.emerald),
                children: [
                  PdfCommonUtils.buildTableHeader('Rank'),
                  PdfCommonUtils.buildTableHeader('Roll No'),
                  PdfCommonUtils.buildTableHeader('Student Name', alignLeft: true),
                  if (includeSubjectColumn)
                    PdfCommonUtils.buildTableHeader('Subject', alignLeft: true),
                  PdfCommonUtils.buildTableHeader('Marks\nObtained'),
                  PdfCommonUtils.buildTableHeader('Max\nMarks'),
                  PdfCommonUtils.buildTableHeader('Percent\n(%)'),
                  PdfCommonUtils.buildTableHeader('Grade /\nStatus'),
                ],
              ),
              ...rankedRows.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                final r = item.row;
                final bg = idx % 2 == 0
                    ? PdfColors.white
                    : PdfCommonUtils.emeraldTint;

                final statusText = r.isPending
                    ? 'Pending'
                    : '${r.grade} (${r.passed ? 'Pass' : 'Fail'})';
                final statusColor = r.isPending
                    ? PdfCommonUtils.slateMuted
                    : (r.passed
                        ? PdfCommonUtils.emerald
                        : PdfCommonUtils.danger);

                return pw.TableRow(
                  decoration: pw.BoxDecoration(color: bg),
                  children: [
                    PdfCommonUtils.buildTableCell(
                      item.rank != null ? '#${item.rank}' : '-',
                      bold: item.rank != null && item.rank! <= 3,
                      color: item.rank == 1
                          ? PdfCommonUtils.emerald
                          : PdfCommonUtils.slateDark,
                    ),
                    PdfCommonUtils.buildTableCell(
                      r.rollNo.isNotEmpty ? r.rollNo : '-',
                      bold: true,
                    ),
                    PdfCommonUtils.buildTableCell(
                      r.studentName,
                      alignLeft: true,
                      bold: true,
                    ),
                    if (includeSubjectColumn)
                      PdfCommonUtils.buildTableCell(
                        r.subject.isNotEmpty ? r.subject : '-',
                        alignLeft: true,
                      ),
                    PdfCommonUtils.buildTableCell(
                      r.isPending ? '-' : _fmtNum(r.marksObtained),
                      bold: !r.isPending,
                    ),
                    PdfCommonUtils.buildTableCell(_fmtNum(r.maxMarks)),
                    PdfCommonUtils.buildTableCell(
                      r.isPending ? '-' : '${r.percentage.toStringAsFixed(1)}%',
                      bold: !r.isPending,
                    ),
                    PdfCommonUtils.buildTableCell(
                      statusText,
                      bold: !r.isPending,
                      color: statusColor,
                    ),
                  ],
                );
              }),
            ],
          ),
          PdfCommonUtils.buildSignaturesBlock(const [
            'Examiner / Mudarris Signature',
            'Principal / Chief Mudarris Signature',
          ]),
        ],
      ),
    );

    return pdf.save();
  }

  /// Generates Single Student Examination Mark Card PDF (`Name`, `Batch`,
  /// `Roll No`, `Admission No`, subject/exam rows, and Internal Exam Average %).
  static Future<Uint8List> generateSingleStudentMarksPdf({
    required StudentModel student,
    required List<MarkModel> marks,
  }) async {
    final logo = await PdfCommonUtils.loadInstitutionEmblem();
    final generatedOn =
        DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());

    final internalMarks = MarkModel.filterInternalMarks(marks)
      ..sort((a, b) => b.examDate.compareTo(a.examDate));
    final externalMarks = marks.where((m) => !m.isInternalExam).toList()
      ..sort((a, b) => b.examDate.compareTo(a.examDate));
    final internalAvg =
        MarkModel.calculateInternalAveragePercent(internalMarks);

    final pdf = pw.Document(
      title: 'Student Mark Card - ${student.name}',
      author: 'AL FATAH INTEGRATED DARS',
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(26, 24, 26, 24),
        header: (context) => PdfCommonUtils.buildInstitutionHeader(
          logoImage: logo,
          reportTitle: 'EXAMINATION MARK SHEET (STUDENT MARK CARD)',
          badgeLabel: 'Batch',
          badgeValue:
              student.batchName.isNotEmpty ? student.batchName : 'Student',
          metadataLine: '',
          generatedOn: generatedOn,
          compact: context.pageNumber > 1,
        ),
        footer: (context) =>
            PdfCommonUtils.buildFooter(context, generatedOn: generatedOn),
        build: (context) => [
          // Student Profile Summary Card
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfCommonUtils.emeraldTint,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: PdfCommonUtils.border, width: 0.7),
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _kvLine('Student Name', student.name.toUpperCase()),
                      _kvLine(
                        'Batch',
                        student.batchName.isNotEmpty ? student.batchName : '-',
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 14),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _kvLine(
                        'Roll Number',
                        student.rollNumber.isNotEmpty ? student.rollNumber : '-',
                      ),
                      _kvLine(
                        'Admission No',
                        student.registerNumber.isNotEmpty
                            ? student.registerNumber
                            : 'Pending',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Internal Examinations Table
          pw.Text(
            'INTERNAL / INSTITUTIONAL EXAMINATION RESULTS',
            style: const pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfCommonUtils.emerald,
            ),
          ),
          pw.SizedBox(height: 6),
          if (internalMarks.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfCommonUtils.emeraldTint,
                borderRadius: pw.BorderRadius.circular(5),
                border: pw.Border.all(color: PdfCommonUtils.border, width: 0.5),
              ),
              child: pw.Text(
                'No Internal Examination results recorded yet.',
                style: const pw.TextStyle(
                  fontSize: 8.5,
                  color: PdfCommonUtils.slateMuted,
                ),
              ),
            )
          else
            pw.Table(
              border:
                  pw.TableBorder.all(color: PdfCommonUtils.border, width: 0.45),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.9),
                1: pw.FlexColumnWidth(1.8),
                2: pw.FixedColumnWidth(62),
                3: pw.FixedColumnWidth(54),
                4: pw.FixedColumnWidth(46),
                5: pw.FixedColumnWidth(50),
                6: pw.FixedColumnWidth(68),
              },
              defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
              children: [
                pw.TableRow(
                  decoration:
                      const pw.BoxDecoration(color: PdfCommonUtils.emerald),
                  children: [
                    PdfCommonUtils.buildTableHeader('Exam Name', alignLeft: true),
                    PdfCommonUtils.buildTableHeader('Subject / Kitab',
                        alignLeft: true),
                    PdfCommonUtils.buildTableHeader('Exam Date'),
                    PdfCommonUtils.buildTableHeader('Marks'),
                    PdfCommonUtils.buildTableHeader('Max'),
                    PdfCommonUtils.buildTableHeader('Percent'),
                    PdfCommonUtils.buildTableHeader('Grade / Status'),
                  ],
                ),
                ...internalMarks.asMap().entries.map((entry) {
                  final m = entry.value;
                  final pct = m.effectivePercentage;
                  final passed = _isPassedGrade(pct, m.grade);
                  final bg = entry.key % 2 == 0
                      ? PdfColors.white
                      : PdfCommonUtils.emeraldTint;
                  return pw.TableRow(
                    decoration: pw.BoxDecoration(color: bg),
                    children: [
                      PdfCommonUtils.buildTableCell(
                        m.examName.isNotEmpty ? m.examName : m.examType,
                        alignLeft: true,
                      ),
                      PdfCommonUtils.buildTableCell(
                        m.subject,
                        alignLeft: true,
                        bold: true,
                      ),
                      PdfCommonUtils.buildTableCell(
                        DateFormat('dd MMM yyyy').format(m.examDate),
                      ),
                      PdfCommonUtils.buildTableCell(
                        _fmtNum(m.marksObtained),
                        bold: true,
                      ),
                      PdfCommonUtils.buildTableCell(_fmtNum(m.maxMarks)),
                      PdfCommonUtils.buildTableCell(
                        '${pct.toStringAsFixed(1)}%',
                      ),
                      PdfCommonUtils.buildTableCell(
                        '${m.grade} (${passed ? 'Pass' : 'Fail'})',
                        bold: true,
                        color: passed
                            ? PdfCommonUtils.emerald
                            : PdfCommonUtils.danger,
                      ),
                    ],
                  );
                }),
                pw.TableRow(
                  decoration:
                      const pw.BoxDecoration(color: PdfCommonUtils.emeraldLight),
                  children: [
                    PdfCommonUtils.buildTableCell(
                      'INTERNAL EXAMINATION AVERAGE (${internalMarks.length} ${internalMarks.length == 1 ? 'Exam' : 'Exams'})',
                      alignLeft: true,
                      bold: true,
                      color: PdfCommonUtils.emerald,
                    ),
                    PdfCommonUtils.buildTableCell(''),
                    PdfCommonUtils.buildTableCell(''),
                    PdfCommonUtils.buildTableCell(''),
                    PdfCommonUtils.buildTableCell(''),
                    PdfCommonUtils.buildTableCell(
                      internalAvg != null
                          ? '${internalAvg.toStringAsFixed(1)}%'
                          : 'N/A',
                      bold: true,
                      color: PdfCommonUtils.emerald,
                    ),
                    PdfCommonUtils.buildTableCell(''),
                  ],
                ),
              ],
            ),

          if (externalMarks.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text(
              'EXTERNAL / BOARD QUALIFICATIONS (EXCLUDED FROM INTERNAL AVERAGE)',
              style: const pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfCommonUtils.slateDark,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Table(
              border:
                  pw.TableBorder.all(color: PdfCommonUtils.border, width: 0.45),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.1),
                1: pw.FlexColumnWidth(1.8),
                2: pw.FixedColumnWidth(46),
                3: pw.FixedColumnWidth(84),
                4: pw.FixedColumnWidth(66),
              },
              defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: PdfColor(0.97, 0.94, 0.82),
                  ),
                  children: [
                    PdfCommonUtils.buildTableHeader(
                      'Qualification',
                      alignLeft: true,
                      textColor: PdfCommonUtils.slateDark,
                    ),
                    PdfCommonUtils.buildTableHeader(
                      'Board / Institution',
                      alignLeft: true,
                      textColor: PdfCommonUtils.slateDark,
                    ),
                    PdfCommonUtils.buildTableHeader(
                      'Year',
                      textColor: PdfCommonUtils.slateDark,
                    ),
                    PdfCommonUtils.buildTableHeader(
                      'Total / %',
                      textColor: PdfCommonUtils.slateDark,
                    ),
                    PdfCommonUtils.buildTableHeader(
                      'Result',
                      textColor: PdfCommonUtils.slateDark,
                    ),
                  ],
                ),
                ...externalMarks.map((q) {
                  final scoreStr = q.totalMaxMarks > 0
                      ? '${_fmtNum(q.totalMarks)}/${_fmtNum(q.totalMaxMarks)} (${q.overallPercentage.toStringAsFixed(1)}%)'
                      : (q.maxMarks > 0
                          ? '${_fmtNum(q.marksObtained)}/${_fmtNum(q.maxMarks)} (${q.percentage.toStringAsFixed(1)}%)'
                          : '${q.overallPercentage.toStringAsFixed(1)}%');
                  return pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.white),
                    children: [
                      PdfCommonUtils.buildTableCell(
                        q.examName,
                        alignLeft: true,
                        bold: true,
                      ),
                      PdfCommonUtils.buildTableCell(
                        q.boardName.isNotEmpty ? q.boardName : '-',
                        alignLeft: true,
                      ),
                      PdfCommonUtils.buildTableCell(
                        q.yearOfPassing.isNotEmpty ? q.yearOfPassing : '-',
                      ),
                      PdfCommonUtils.buildTableCell(scoreStr),
                      PdfCommonUtils.buildTableCell(
                        q.overallResult.isNotEmpty
                            ? q.overallResult
                            : q.overallGrade,
                        bold: true,
                      ),
                    ],
                  );
                }),
              ],
            ),
          ],

          PdfCommonUtils.buildSignaturesBlock(const [
            'Examiner / Mudarris Signature',
            'Principal / Chief Mudarris Signature',
          ]),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _kvLine(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$label: ',
              style: const pw.TextStyle(
                fontSize: 8,
                color: PdfCommonUtils.slateMuted,
              ),
            ),
            pw.TextSpan(
              text: PdfCommonUtils.safeText(value),
              style: const pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfCommonUtils.slateDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
