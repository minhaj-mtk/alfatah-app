import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/student_model.dart';
import '../models/attendance_model.dart';

class MonthlyStudentAttendanceData {
  final StudentModel student;
  final Map<int, String> dayStatuses; // 1..31 -> 'P', 'A', '-'
  final int totalPresent;
  final int totalAbsent;
  final double percentage;

  MonthlyStudentAttendanceData({
    required this.student,
    required this.dayStatuses,
    required this.totalPresent,
    required this.totalAbsent,
    required this.percentage,
  });
}

class AttendancePdfService {
  /// Generate Monthly Matrix Attendance Register PDF
  static Future<Uint8List> generateMonthlyMatrixPdf({
    required String institutionName,
    required String institutionLocation,
    required String monthYearString,
    required int year,
    required int month,
    required String academicYear,
    required String batchName,
    required List<StudentModel> students,
    required List<AttendanceModel> attendanceRecords,
  }) async {
    final pdf = pw.Document(
      title: 'Monthly Attendance Register - $batchName - $monthYearString',
      author: 'Masjid Al Fatah Integrated Dars',
    );

    // Number of days in the month
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final monthPrefix = '$year-${month.toString().padLeft(2, '0')}-';
    final generatedDate = DateFormat('dd-MM-yyyy').format(DateTime.now());

    // Filter relevant records for the month and batch
    final monthRecords = attendanceRecords.where((r) => r.date.startsWith(monthPrefix)).toList();

    // Identify working days (days where at least 1 attendance record was saved)
    final workingDaysSet = <int>{};
    for (final r in monthRecords) {
      final parts = r.date.split('-');
      if (parts.length == 3) {
        final d = int.tryParse(parts[2]);
        if (d != null && d >= 1 && d <= daysInMonth) {
          workingDaysSet.add(d);
        }
      }
    }

    // Try loading logo emblem if available
    pw.MemoryImage? logoImage;
    try {
      final byteData = await rootBundle.load('assets/images/logo_icon.png');
      logoImage = pw.MemoryImage(byteData.buffer.asUint8List());
    } catch (_) {
      try {
        final byteData = await rootBundle.load('assets/images/masjid_emblem.png');
        logoImage = pw.MemoryImage(byteData.buffer.asUint8List());
      } catch (_) {}
    }

    // Prepare student attendance data sorted strictly by numeric Roll Number ascending
    final sortedStudents = List<StudentModel>.from(students)
      ..sort(StudentModel.compareByRollNumber);
    final List<MonthlyStudentAttendanceData> studentDataList = [];

    for (final student in sortedStudents) {
      final Map<int, String> dayStatuses = {};
      int presentCount = 0;
      int absentCount = 0;

      for (int d = 1; d <= daysInMonth; d++) {
        final dateStr = '$year-${month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
        final matches = monthRecords.where((r) => r.studentId == student.studentId && r.date == dateStr).toList();

        if (matches.isNotEmpty) {
          final isPresent = matches.any((r) => r.isPresent);
          if (isPresent) {
            dayStatuses[d] = 'P';
            presentCount++;
          } else {
            dayStatuses[d] = 'A';
            absentCount++;
          }
        } else if (workingDaysSet.contains(d)) {
          // Session held on this date, but this student wasn't marked present -> Absent
          dayStatuses[d] = 'A';
          absentCount++;
        } else {
          // Non-working day / Holiday
          dayStatuses[d] = '-';
        }
      }

      final totalMarked = presentCount + absentCount;
      final pct = totalMarked > 0 ? (presentCount / totalMarked * 100) : 0.0;

      studentDataList.add(
        MonthlyStudentAttendanceData(
          student: student,
          dayStatuses: dayStatuses,
          totalPresent: presentCount,
          totalAbsent: absentCount,
          percentage: pct,
        ),
      );
    }

    // Calculate daily present totals
    final Map<int, int> dailyPresentCount = {};
    for (int d = 1; d <= daysInMonth; d++) {
      if (workingDaysSet.contains(d)) {
        int count = 0;
        for (final item in studentDataList) {
          if (item.dayStatuses[d] == 'P') count++;
        }
        dailyPresentCount[d] = count;
      }
    }

    final totalBatchPresent = studentDataList.fold<int>(0, (sum, item) => sum + item.totalPresent);
    final totalBatchAbsent = studentDataList.fold<int>(0, (sum, item) => sum + item.totalAbsent);
    final int grandMarked = totalBatchPresent + totalBatchAbsent;
    final double overallBatchPct = grandMarked > 0 ? (totalBatchPresent / grandMarked * 100) : 0.0;

    // Table Column Widths
    final Map<int, pw.TableColumnWidth> columnWidths = {
      0: const pw.FixedColumnWidth(22), // Sl No
      1: const pw.FixedColumnWidth(115), // Student Name
      for (int i = 0; i < daysInMonth; i++)
        (i + 2): const pw.FlexColumnWidth(1), // Days 1..daysInMonth
      (daysInMonth + 2): const pw.FixedColumnWidth(38), // Total Present (P)
      (daysInMonth + 3): const pw.FixedColumnWidth(38), // Total Absent (A)
      (daysInMonth + 4): const pw.FixedColumnWidth(42), // Percentage (%)
    };

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        orientation: pw.PageOrientation.natural,
        margin: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        header: (pw.Context context) {
          return pw.Column(
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  if (logoImage != null)
                    pw.Container(
                      width: 42,
                      height: 42,
                      child: pw.Image(logoImage),
                    )
                  else
                    pw.SizedBox(width: 42),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        // Line 1: MASJID AL FATAH INTEGRATED DARS (Bold, large header, Pulamanthole, Malappuram)
                        pw.RichText(
                          textAlign: pw.TextAlign.center,
                          text: pw.TextSpan(
                            children: [
                              pw.TextSpan(
                                text: institutionName.toUpperCase(),
                                style: const pw.TextStyle(
                                  fontSize: 14,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColor(0.18, 0.35, 0.11), // #2E5A1C
                                ),
                              ),
                              pw.TextSpan(
                                text: '  ($institutionLocation)',
                                style: const pw.TextStyle(
                                  fontSize: 9,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.grey700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        // Line 2: MONTHLY ATTENDANCE REGISTER - [Selected Month & Year]
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 1.5),
                          decoration: pw.BoxDecoration(
                            color: const PdfColor(0.95, 0.98, 0.93),
                            borderRadius: pw.BorderRadius.circular(3),
                            border: pw.Border.all(color: const PdfColor(0.18, 0.35, 0.11), width: 0.5),
                          ),
                          child: pw.Text(
                            'MONTHLY ATTENDANCE REGISTER - ${monthYearString.toUpperCase()}',
                            style: const pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor(0.18, 0.35, 0.11),
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        // Line 3: Academic Year: 2025-2026 | Batch: [Selected Batch Name] | Generated On: [Current Date]
                        pw.Text(
                          'Academic Year: $academicYear | Batch: $batchName | Generated On: $generatedDate',
                          style: const pw.TextStyle(
                            fontSize: 7.5,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 42),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Container(height: 1.5, color: const PdfColor(0.18, 0.35, 0.11)),
              pw.SizedBox(height: 5),
            ],
          );
        },
        footer: (pw.Context context) {
          return pw.Column(
            children: [
              pw.SizedBox(height: 10),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Container(width: 170, height: 0.75, color: PdfColors.grey700),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'Class Teacher Signature',
                        style: const pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        'Page ${context.pageNumber} of ${context.pagesCount}',
                        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
                      ),
                      pw.Text(
                        'Masjid Al Fatah Academic System | Official Monthly Register',
                        style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey500),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(width: 170, height: 0.75, color: PdfColors.grey700),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'Principal / Mudarris Signature',
                        style: const pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
        build: (pw.Context context) {
          return [
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
              columnWidths: columnWidths,
              defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
              children: [
                // Header Row
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: PdfColor(0.18, 0.35, 0.11), // #2E5A1C subtle green fill
                  ),
                  children: [
                    _buildHeaderCell('Sl No'),
                    _buildHeaderCell('Student Name', alignLeft: true),
                    for (int d = 1; d <= daysInMonth; d++)
                      _buildHeaderCell('$d', isDay: true),
                    _buildHeaderCell('Total\nPresent (P)'),
                    _buildHeaderCell('Total\nAbsent (A)'),
                    _buildHeaderCell('Percentage\n(%)'),
                  ],
                ),

                // Data Rows for Each Student
                ...studentDataList.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;
                  final isEvenRow = index % 2 == 0;
                  final rowBgColor = isEvenRow ? PdfColors.white : const PdfColor(0.98, 0.99, 0.98);

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(color: rowBgColor),
                    children: [
                      // Sl No
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                        child: pw.Center(
                          child: pw.Text(
                            '${index + 1}',
                            style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800),
                          ),
                        ),
                      ),

                      // Student Name + Roll Number
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
                        child: pw.Row(
                          children: [
                            pw.Expanded(
                              child: pw.Text(
                                item.student.name,
                                maxLines: 1,
                                overflow: pw.TextOverflow.clip,
                                style: const pw.TextStyle(
                                  fontSize: 7,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.grey900,
                                ),
                              ),
                            ),
                            if (item.student.rollNumber.isNotEmpty)
                              pw.Text(
                                ' (${item.student.rollNumber})',
                                style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey600),
                              ),
                          ],
                        ),
                      ),

                      // Day Cells (1..daysInMonth)
                      for (int d = 1; d <= daysInMonth; d++)
                        _buildDayCell(item.dayStatuses[d] ?? '-'),

                      // Total Present (P)
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                        child: pw.Center(
                          child: pw.Text(
                            '${item.totalPresent}',
                            style: const pw.TextStyle(
                              fontSize: 7,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor(0.11, 0.45, 0.15), // Subtle green
                            ),
                          ),
                        ),
                      ),

                      // Total Absent (A)
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                        child: pw.Center(
                          child: pw.Text(
                            '${item.totalAbsent}',
                            style: const pw.TextStyle(
                              fontSize: 7,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor(0.75, 0.15, 0.15), // Subtle red
                            ),
                          ),
                        ),
                      ),

                      // Percentage (%)
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                        child: pw.Center(
                          child: pw.Text(
                            item.percentage % 1 == 0
                                ? '${item.percentage.toInt()}%'
                                : '${item.percentage.toStringAsFixed(1)}%',
                            style: pw.TextStyle(
                              fontSize: 7,
                              fontWeight: pw.FontWeight.bold,
                              color: item.percentage >= 75
                                  ? const PdfColor(0.11, 0.45, 0.15)
                                  : (item.percentage >= 50
                                      ? const PdfColor(0.85, 0.5, 0.05)
                                      : const PdfColor(0.75, 0.15, 0.15)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }),

                // Summary Row (Daily Total Present)
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: PdfColor(0.93, 0.95, 0.91), // Soft green-grey tint
                  ),
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Center(
                        child: pw.Text(
                          'TOT',
                          style: const pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900),
                        ),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                      child: pw.Text(
                        'Total Present Daily',
                        style: const pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900),
                      ),
                    ),
                    for (int d = 1; d <= daysInMonth; d++)
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 3),
                        child: pw.Center(
                          child: pw.Text(
                            workingDaysSet.contains(d) ? '${dailyPresentCount[d] ?? 0}' : '-',
                            style: pw.TextStyle(
                              fontSize: 6,
                              fontWeight: pw.FontWeight.bold,
                              color: workingDaysSet.contains(d) ? const PdfColor(0.11, 0.45, 0.15) : PdfColors.grey500,
                            ),
                          ),
                        ),
                      ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Center(
                        child: pw.Text(
                          '$totalBatchPresent',
                          style: const pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColor(0.11, 0.45, 0.15)),
                        ),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Center(
                        child: pw.Text(
                          '$totalBatchAbsent',
                          style: const pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColor(0.75, 0.15, 0.15)),
                        ),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Center(
                        child: pw.Text(
                          overallBatchPct % 1 == 0
                              ? '${overallBatchPct.toInt()}%'
                              : '${overallBatchPct.toStringAsFixed(1)}%',
                          style: const pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildHeaderCell(
    String text, {
    bool alignLeft = false,
    bool isDay = false,
  }) {
    return pw.Container(
      padding: pw.EdgeInsets.symmetric(
        vertical: 2.5,
        horizontal: alignLeft ? 4 : 1,
      ),
      child: pw.Align(
        alignment: alignLeft ? pw.Alignment.centerLeft : pw.Alignment.center,
        child: pw.Text(
          text,
          textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
          style: pw.TextStyle(
            color: PdfColors.white,
            fontWeight: pw.FontWeight.bold,
            fontSize: isDay ? 6.5 : (text.contains('\n') ? 5.5 : 7),
          ),
        ),
      ),
    );
  }

  static pw.Widget _buildDayCell(String status) {
    PdfColor bgColor;
    PdfColor textColor;
    String displaySymbol = status;

    if (status == 'P') {
      bgColor = const PdfColor(0.92, 0.97, 0.92); // Subtle green
      textColor = const PdfColor(0.11, 0.45, 0.15); // Rich green
    } else if (status == 'A') {
      bgColor = const PdfColor(0.99, 0.92, 0.92); // Subtle red
      textColor = const PdfColor(0.75, 0.15, 0.15); // Rich red
    } else {
      bgColor = PdfColors.white;
      textColor = PdfColors.grey500;
      displaySymbol = '-';
    }

    return pw.Container(
      color: bgColor,
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Center(
        child: pw.Text(
          displaySymbol,
          style: pw.TextStyle(
            color: textColor,
            fontWeight: (status == 'P' || status == 'A') ? pw.FontWeight.bold : pw.FontWeight.normal,
            fontSize: 6.5,
          ),
        ),
      ),
    );
  }

  /// Trigger Printing or PDF Preview dialog via Printing.layoutPdf
  static Future<void> printOrExportMonthlyMatrixPdf({
    required String institutionName,
    required String institutionLocation,
    required String monthYearString,
    required int year,
    required int month,
    required String academicYear,
    required String batchName,
    required List<StudentModel> students,
    required List<AttendanceModel> attendanceRecords,
  }) async {
    final pdfBytes = await generateMonthlyMatrixPdf(
      institutionName: institutionName,
      institutionLocation: institutionLocation,
      monthYearString: monthYearString,
      year: year,
      month: month,
      academicYear: academicYear,
      batchName: batchName,
      students: students,
      attendanceRecords: attendanceRecords,
    );

    final cleanBatch = batchName.replaceAll(RegExp(r'[^\w\s-]'), '').trim().replaceAll(' ', '_');
    final cleanMonth = monthYearString.replaceAll(' ', '_');

    await Printing.layoutPdf(
      name: 'Attendance_Register_${cleanBatch}_$cleanMonth.pdf',
      format: PdfPageFormat.a4.landscape,
      usePrinterSettings: true,
      onLayout: (PdfPageFormat format) async => pdfBytes,
    );
  }
}
