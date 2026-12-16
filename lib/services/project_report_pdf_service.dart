import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/student_model.dart';
import '../models/student_project_model.dart';
import 'pdf_common_utils.dart';

/// Official A4 PDF generator for dedicated Project & Assignment Reports
/// (exportable per Project / Batch or per Student).
class ProjectReportPdfService {
  ProjectReportPdfService._();

  static String _fmtDateKey(String dateKey) {
    final parsed = StudentProjectModel.parseDateKey(dateKey);
    if (parsed == null) return dateKey.trim().isNotEmpty ? dateKey.trim() : '-';
    return DateFormat('dd MMM yyyy').format(parsed);
  }

  static String _fmtScore(double value) {
    return (value - value.truncateToDouble()).abs() < 0.01
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }

  static String buildProjectFileName({
    required String projectName,
    String? batchName,
  }) {
    final pSlug = PdfCommonUtils.safeFileSlug(
      projectName.isNotEmpty ? projectName : 'Project',
      fallback: 'Project',
    );
    final bSlug = (batchName != null &&
            batchName.trim().isNotEmpty &&
            batchName != 'All Active Batches')
        ? '_${PdfCommonUtils.safeFileSlug(batchName)}'
        : '';
    return 'Project_Report_$pSlug$bSlug.pdf';
  }

  static String buildStudentProjectsFileName(StudentModel student) {
    final nameSlug = PdfCommonUtils.safeFileSlug(
      student.name.isNotEmpty ? student.name : 'Student',
      fallback: 'Student',
    );
    return 'Projects_Report_$nameSlug.pdf';
  }

  static PdfColor _statusColor(StudentProjectModel p) {
    if (p.isEvaluated) return PdfCommonUtils.emerald;
    if (p.isSubmitted) return PdfCommonUtils.blueFg;
    if (p.isOverdue) return PdfCommonUtils.danger;
    return PdfCommonUtils.amberFg;
  }

  static PdfColor _statusBg(StudentProjectModel p) {
    if (p.isEvaluated) return PdfCommonUtils.emeraldLight;
    if (p.isSubmitted) return PdfCommonUtils.blueBg;
    if (p.isOverdue) return PdfCommonUtils.dangerBg;
    return PdfCommonUtils.amberBg;
  }

  static String _statusLabel(StudentProjectModel p) {
    if (p.isEvaluated) return 'Evaluated';
    if (p.isSubmitted) return 'Submitted';
    if (p.isOverdue) return 'Overdue';
    return 'Pending';
  }

  /// Generates a Project/Batch evaluation report PDF covering all students
  /// assigned to the project(s).
  static Future<Uint8List> generateProjectBatchPdf({
    required String projectName,
    required String taskDescription,
    required String batchLabel,
    required String assignedDate,
    required String dueDate,
    required double maxMarks,
    required List<StudentProjectModel> records,
  }) async {
    final logo = await PdfCommonUtils.loadInstitutionEmblem();
    final generatedOn =
        DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());

    final sorted = List<StudentProjectModel>.from(records)
      ..sort(StudentProjectModel.compareByRollThenName);

    final totalAssigned = sorted.length;
    final submittedOrGradedCount =
        sorted.where((p) => p.isSubmittedOrEvaluated).length;
    final evaluatedCount = sorted.where((p) => p.isEvaluated).length;
    final avgPct = StudentProjectModel.calculateAveragePercent(sorted);

    final pdf = pw.Document(
      title: 'Project Report - ${PdfCommonUtils.safeText(projectName)}',
      author: 'AL FATAH INTEGRATED DARS',
      subject: 'Student Project & Assignment Report',
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(24, 20, 24, 18),
        header: (context) => PdfCommonUtils.buildInstitutionHeader(
          logoImage: logo,
          reportTitle: 'STUDENT PROJECT & ASSIGNMENT REPORT',
          badgeLabel: 'BATCH / TARGET',
          badgeValue: batchLabel.isNotEmpty ? batchLabel : 'All Batches',
          metadataLine:
              'Project: $projectName | Assigned: ${_fmtDateKey(assignedDate)} | Due: ${_fmtDateKey(dueDate)} | Max Marks: ${_fmtScore(maxMarks)}',
          generatedOn: generatedOn,
          compact: context.pageNumber > 1,
        ),
        footer: (context) =>
            PdfCommonUtils.buildFooter(context, generatedOn: generatedOn),
        build: (context) => [
          // Project Details & Task Description Card
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfCommonUtils.cardSurface,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(
                color: PdfCommonUtils.cardBorder,
                width: 0.7,
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        PdfCommonUtils.safeText(projectName),
                        style: const pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfCommonUtils.emerald,
                        ),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: pw.BoxDecoration(
                        color: PdfCommonUtils.emeraldLight,
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Text(
                        'Max Marks: ${_fmtScore(maxMarks)}',
                        style: const pw.TextStyle(
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfCommonUtils.emerald,
                        ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Assigned: ${_fmtDateKey(assignedDate)}   |   Submission Due Date: ${_fmtDateKey(dueDate)}',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfCommonUtils.slateMuted,
                  ),
                ),
                if (taskDescription.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 5),
                  pw.Text(
                    'Task / Instructions: ${PdfCommonUtils.safeText(taskDescription)}',
                    style: const pw.TextStyle(
                      fontSize: 8.2,
                      color: PdfCommonUtils.slateDark,
                      lineSpacing: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          pw.SizedBox(height: 9),

          // Summary Statistics Row
          pw.Row(
            children: [
              PdfCommonUtils.buildStatTile(
                'Total Assigned',
                '$totalAssigned',
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Submitted Count',
                '$submittedOrGradedCount',
                highlight: submittedOrGradedCount > 0,
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Evaluated',
                '$evaluatedCount',
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Average Project Score',
                avgPct != null ? '${avgPct.toStringAsFixed(1)}%' : 'N/A',
                highlight: true,
              ),
            ],
          ),
          pw.SizedBox(height: 10),

          if (sorted.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: PdfCommonUtils.emeraldTint,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: PdfCommonUtils.border),
              ),
              child: pw.Text(
                'No students match this project filter.',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfCommonUtils.slateMuted,
                ),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(
                color: PdfCommonUtils.border,
                width: 0.5,
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(0.75), // Roll No
                1: pw.FlexColumnWidth(2.1), // Student Name
                2: pw.FlexColumnWidth(1.05), // Status
                3: pw.FlexColumnWidth(1.15), // Submitted Date
                4: pw.FlexColumnWidth(1.05), // Marks / Max
                5: pw.FlexColumnWidth(0.85), // %
                6: pw.FlexColumnWidth(1.9), // Remarks
              },
              children: [
                pw.TableRow(
                  repeat: true,
                  decoration:
                      const pw.BoxDecoration(color: PdfCommonUtils.emerald),
                  children: [
                    PdfCommonUtils.buildTableHeader('Roll No'),
                    PdfCommonUtils.buildTableHeader(
                      'Student Name',
                      alignLeft: true,
                    ),
                    PdfCommonUtils.buildTableHeader('Status'),
                    PdfCommonUtils.buildTableHeader('Submitted Date'),
                    PdfCommonUtils.buildTableHeader('Marks / Max'),
                    PdfCommonUtils.buildTableHeader('Score %'),
                    PdfCommonUtils.buildTableHeader(
                      'Remarks',
                      alignLeft: true,
                    ),
                  ],
                ),
                ...sorted.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final p = entry.value;
                  final bg = idx.isEven
                      ? PdfColors.white
                      : PdfCommonUtils.emeraldTint;
                  final pct = p.percentage;
                  final marksText = p.marksObtained != null
                      ? '${_fmtScore(p.marksObtained!)} / ${_fmtScore(p.maxMarks)}'
                      : '-';
                  final pctText =
                      pct != null ? '${pct.toStringAsFixed(1)}%' : '-';
                  final remarkText = p.remarks.trim().isNotEmpty
                      ? p.remarks.trim()
                      : (p.submissionNote.trim().isNotEmpty
                          ? 'Note: ${p.submissionNote.trim()}'
                          : '-');

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(color: bg),
                    children: [
                      PdfCommonUtils.buildTableCell(
                        p.rollNumber.isNotEmpty ? '#${p.rollNumber}' : '-',
                        bold: true,
                      ),
                      PdfCommonUtils.buildTableCell(
                        p.studentName,
                        alignLeft: true,
                        bold: true,
                      ),
                      PdfCommonUtils.buildTableCell(
                        _statusLabel(p),
                        bold: true,
                        color: _statusColor(p),
                        backgroundColor: _statusBg(p),
                      ),
                      PdfCommonUtils.buildTableCell(
                        p.submittedDate.trim().isNotEmpty
                            ? _fmtDateKey(p.submittedDate)
                            : '-',
                      ),
                      PdfCommonUtils.buildTableCell(marksText, bold: true),
                      PdfCommonUtils.buildTableCell(pctText, bold: pct != null),
                      PdfCommonUtils.buildTableCell(
                        remarkText,
                        alignLeft: true,
                        color: p.remarks.trim().isNotEmpty
                            ? PdfCommonUtils.slateDark
                            : PdfCommonUtils.slateMuted,
                      ),
                    ],
                  );
                }),
              ],
            ),

          pw.SizedBox(height: 16),
          PdfCommonUtils.buildSignaturesBlock(const [
            'Class Mudarris / Ustadh',
            'Project Evaluator / Examiner',
            'Principal / Chief Mudarris',
          ]),
        ],
      ),
    );

    return pdf.save();
  }

  /// Generates a single-student Project & Assignment summary PDF covering all
  /// projects assigned to [student].
  static Future<Uint8List> generateStudentProjectsPdf({
    required StudentModel student,
    required List<StudentProjectModel> projects,
  }) async {
    final logo = await PdfCommonUtils.loadInstitutionEmblem();
    final generatedOn =
        DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());

    final sorted = List<StudentProjectModel>.from(projects)
      ..sort((a, b) => b.assignedDate.compareTo(a.assignedDate));

    final totalAssigned = sorted.length;
    final submittedOrGradedCount =
        sorted.where((p) => p.isSubmittedOrEvaluated).length;
    final evaluatedCount = sorted.where((p) => p.isEvaluated).length;
    final avgPct = StudentProjectModel.calculateAveragePercent(sorted);

    final pdf = pw.Document(
      title: 'Projects Report - ${PdfCommonUtils.safeText(student.name)}',
      author: 'AL FATAH INTEGRATED DARS',
      subject: 'Student Projects & Assignments Summary',
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(24, 20, 24, 18),
        header: (context) => PdfCommonUtils.buildInstitutionHeader(
          logoImage: logo,
          reportTitle: 'STUDENT PROJECTS & ASSIGNMENTS REPORT',
          badgeLabel: 'BATCH',
          badgeValue:
              student.batchName.isNotEmpty ? student.batchName : 'Dars Batch',
          metadataLine:
              'Student: ${student.name} | Roll: ${student.rollNumber.isNotEmpty ? '#${student.rollNumber}' : '-'} | Adm No: ${student.registerNumber.isNotEmpty ? student.registerNumber : '-'}',
          generatedOn: generatedOn,
          compact: context.pageNumber > 1,
        ),
        footer: (context) =>
            PdfCommonUtils.buildFooter(context, generatedOn: generatedOn),
        build: (context) => [
          pw.Row(
            children: [
              PdfCommonUtils.buildStatTile('Total Assigned', '$totalAssigned'),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Submitted Count',
                '$submittedOrGradedCount',
                highlight: submittedOrGradedCount > 0,
              ),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile('Evaluated', '$evaluatedCount'),
              pw.SizedBox(width: 8),
              PdfCommonUtils.buildStatTile(
                'Average Project Score',
                avgPct != null ? '${avgPct.toStringAsFixed(1)}%' : 'N/A',
                highlight: true,
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          if (sorted.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: PdfCommonUtils.emeraldTint,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: PdfCommonUtils.border),
              ),
              child: pw.Text(
                'No projects or assignments recorded for this student yet.',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfCommonUtils.slateMuted,
                ),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(
                color: PdfCommonUtils.border,
                width: 0.5,
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.2), // Project Name
                1: pw.FlexColumnWidth(1.05), // Assigned
                2: pw.FlexColumnWidth(1.05), // Due
                3: pw.FlexColumnWidth(0.95), // Status
                4: pw.FlexColumnWidth(1.05), // Submitted
                5: pw.FlexColumnWidth(1.0), // Marks
                6: pw.FlexColumnWidth(0.8), // %
                7: pw.FlexColumnWidth(1.6), // Remarks
              },
              children: [
                pw.TableRow(
                  repeat: true,
                  decoration:
                      const pw.BoxDecoration(color: PdfCommonUtils.emerald),
                  children: [
                    PdfCommonUtils.buildTableHeader(
                      'Project / Assignment',
                      alignLeft: true,
                    ),
                    PdfCommonUtils.buildTableHeader('Assigned'),
                    PdfCommonUtils.buildTableHeader('Due Date'),
                    PdfCommonUtils.buildTableHeader('Status'),
                    PdfCommonUtils.buildTableHeader('Submitted'),
                    PdfCommonUtils.buildTableHeader('Marks / Max'),
                    PdfCommonUtils.buildTableHeader('Score %'),
                    PdfCommonUtils.buildTableHeader(
                      'Remarks',
                      alignLeft: true,
                    ),
                  ],
                ),
                ...sorted.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final p = entry.value;
                  final bg = idx.isEven
                      ? PdfColors.white
                      : PdfCommonUtils.emeraldTint;
                  final pct = p.percentage;
                  final marksText = p.marksObtained != null
                      ? '${_fmtScore(p.marksObtained!)} / ${_fmtScore(p.maxMarks)}'
                      : '-';
                  final pctText =
                      pct != null ? '${pct.toStringAsFixed(1)}%' : '-';

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(color: bg),
                    children: [
                      PdfCommonUtils.buildTableCell(
                        p.projectName,
                        alignLeft: true,
                        bold: true,
                      ),
                      PdfCommonUtils.buildTableCell(_fmtDateKey(p.assignedDate)),
                      PdfCommonUtils.buildTableCell(_fmtDateKey(p.dueDate)),
                      PdfCommonUtils.buildTableCell(
                        _statusLabel(p),
                        bold: true,
                        color: _statusColor(p),
                        backgroundColor: _statusBg(p),
                      ),
                      PdfCommonUtils.buildTableCell(
                        p.submittedDate.trim().isNotEmpty
                            ? _fmtDateKey(p.submittedDate)
                            : '-',
                      ),
                      PdfCommonUtils.buildTableCell(marksText, bold: true),
                      PdfCommonUtils.buildTableCell(pctText, bold: pct != null),
                      PdfCommonUtils.buildTableCell(
                        p.remarks.trim().isNotEmpty ? p.remarks.trim() : '-',
                        alignLeft: true,
                      ),
                    ],
                  );
                }),
              ],
            ),
          pw.SizedBox(height: 16),
          PdfCommonUtils.buildSignaturesBlock(const [
            'Class Mudarris / Ustadh',
            'Principal / Chief Mudarris',
            'Parent / Guardian',
          ]),
        ],
      ),
    );

    return pdf.save();
  }
}
