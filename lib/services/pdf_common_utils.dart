import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/app_theme.dart';
import '../models/student_daily_report_model.dart';
import '../models/student_weekly_sulook_model.dart';

/// Consistency counts and percentage for one spiritual routine category.
class PdfRoutineConsistencyStat {
  final String label;
  final double? percent;
  final int doneCount;
  final int partialCount;
  final int absentCount;
  final int medicalCount;

  const PdfRoutineConsistencyStat({
    required this.label,
    required this.percent,
    required this.doneCount,
    required this.partialCount,
    required this.absentCount,
    required this.medicalCount,
  });

  List<String> get subParts {
    final parts = <String>[
      if (doneCount > 0) '$doneCount Done',
      if (partialCount > 0) '$partialCount Partial',
      if (absentCount > 0) '$absentCount Absent',
      if (medicalCount > 0) '$medicalCount Medical',
    ];
    return parts.isNotEmpty ? parts : const ['Not Recorded'];
  }

  String get subLabel => subParts.join(' | ');
}

/// Aggregated Monthly / Period Activity & Sulook metrics rendered into visual cards.
class PdfActivitySulookSummary {
  final int daysLogged;
  final List<PdfRoutineConsistencyStat> routines;
  final double? activeAvg;
  final double? disciplineAvg;
  final double? prevLessonAvg;
  final double? combinedClassAvg;
  final double? sulookAvg;
  final int sulookWeekCount;
  final List<String> weeklyRemarksNotes;

  const PdfActivitySulookSummary({
    required this.daysLogged,
    required this.routines,
    required this.activeAvg,
    required this.disciplineAvg,
    required this.prevLessonAvg,
    required this.combinedClassAvg,
    required this.sulookAvg,
    required this.sulookWeekCount,
    this.weeklyRemarksNotes = const [],
  });

  bool get hasAnyData =>
      daysLogged > 0 || sulookWeekCount > 0 || sulookAvg != null;

  factory PdfActivitySulookSummary.fromReports({
    required List<StudentDailyReportModel> dailyReports,
    required List<StudentWeeklySulookModel> weeklySulook,
  }) {
    PdfRoutineConsistencyStat computeRoutine(
      String label,
      String? Function(StudentDailyReportModel r) selector,
    ) {
      int done = 0;
      int partial = 0;
      int absent = 0;
      int medical = 0;
      for (final r in dailyReports) {
        final raw = selector(r)?.trim().toLowerCase();
        if (raw == null || raw.isEmpty) continue;
        switch (raw) {
          case 'done':
            done++;
            break;
          case 'partial':
            partial++;
            break;
          case 'absent':
            absent++;
            break;
          case 'medical':
            medical++;
            break;
        }
      }
      final counted = done + partial + absent;
      final double? pct = counted > 0
          ? (((done * 100.0) + (partial * 50.0)) / counted).clamp(0.0, 100.0)
          : null;
      return PdfRoutineConsistencyStat(
        label: label,
        percent: pct,
        doneCount: done,
        partialCount: partial,
        absentCount: absent,
        medicalCount: medical,
      );
    }

    double? avgField(double? Function(StudentDailyReportModel r) selector) {
      final values = dailyReports.map(selector).whereType<double>().toList();
      if (values.isEmpty) return null;
      final total = values.fold<double>(0.0, (acc, v) => acc + v);
      return (total / values.length).clamp(0.0, 100.0);
    }

    final sulookAvg = weeklySulook.isNotEmpty
        ? (weeklySulook.fold<double>(0.0, (acc, w) => acc + w.sulookScore) /
                weeklySulook.length)
            .clamp(0.0, 100.0)
        : null;

    final sortedWeeks = List<StudentWeeklySulookModel>.from(weeklySulook)
      ..sort((a, b) => a.weekEndDate.compareTo(b.weekEndDate));
    final remarks = <String>[];
    for (final w in sortedWeeks) {
      final r = w.remarks.trim();
      if (r.isEmpty) continue;
      final wk =
          w.weekLabel.trim().isNotEmpty ? w.weekLabel.trim() : w.weekEndDate;
      remarks.add('$wk (${ReportParseUtils.formatScore(w.sulookScore)}/100): $r');
    }

    return PdfActivitySulookSummary(
      daysLogged: dailyReports.length,
      routines: [
        computeRoutine("Jama'th", (r) => r.jamath),
        computeRoutine('Haddad & Thasbeeh', (r) => r.haddadThasbeeh),
        computeRoutine("Qira'th", (r) => r.qirath),
      ],
      activeAvg: avgField((r) => r.classActive),
      disciplineAvg: avgField((r) => r.classDiscipline),
      prevLessonAvg: avgField((r) => r.classPreviousLesson),
      combinedClassAvg: avgField((r) => r.classAverage),
      sulookAvg: sulookAvg,
      sulookWeekCount: weeklySulook.length,
      weeklyRemarksNotes: remarks,
    );
  }
}

/// Shared Noorani Emerald PDF styling constants, institutional header/footer
/// builders, WinAnsi-safe text normalizer, and cross-platform export helper.
class PdfCommonUtils {
  PdfCommonUtils._();

  static const PdfColor emerald = PdfColor(0.114, 0.263, 0.078); // #1D4314
  static const PdfColor emeraldLight = PdfColor(0.910, 0.961, 0.914); // #E8F5E9
  static const PdfColor emeraldTint = PdfColor(0.969, 0.984, 0.969);
  static const PdfColor gold = PdfColor(0.753, 0.569, 0.110);
  static const PdfColor amberBg = PdfColor(0.996, 0.953, 0.780);
  static const PdfColor amberFg = PdfColor(0.573, 0.251, 0.055);
  static const PdfColor blueBg = PdfColor(0.878, 0.949, 0.996);
  static const PdfColor blueFg = PdfColor(0.012, 0.412, 0.631);
  static const PdfColor slateDark = PdfColor(0.059, 0.090, 0.165); // #0F172A
  static const PdfColor slateMuted = PdfColor(0.392, 0.455, 0.545); // #64748B
  static const PdfColor border = PdfColor(0.863, 0.894, 0.875);
  static const PdfColor danger = PdfColor(0.725, 0.110, 0.110);
  static const PdfColor dangerBg = PdfColor(0.996, 0.925, 0.925);

  // Activity & Sulook Progress-Bar Card Palette
  static const PdfColor cardSurface = PdfColor(0.976, 0.984, 0.980); // #F9FBFA
  static const PdfColor cardBorder = PdfColor(0.855, 0.894, 0.871); // #DAE4DE
  static const PdfColor emeraldProgress = PdfColor(0.106, 0.302, 0.180); // #1B4D2E
  static const PdfColor amberProgress = PdfColor(0.851, 0.467, 0.024); // #D97706
  static const PdfColor barTrack = PdfColor(0.898, 0.925, 0.906); // #E5ECE7
  static const PdfColor sulookBg = PdfColor(0.941, 0.969, 0.949); // #F0F7F2
  static const PdfColor sulookBorder = PdfColor(0.820, 0.898, 0.843); // #D1E5D7
  static const PdfColor sulookTrack = PdfColor(0.843, 0.910, 0.863); // #D7E8DC
  static const PdfColor pillGreenBg = PdfColor(0.855, 0.945, 0.882); // #DAF1E1

  /// Normalizes strings to WinAnsi-safe characters cleanly for built-in PDF fonts.
  static String safeText(String raw) {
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

  /// Formats a clean filename token without unsupported filesystem characters.
  static String safeFileSlug(String raw, {String fallback = 'Report'}) {
    final cleaned = safeText(raw)
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    return cleaned.isNotEmpty ? cleaned : fallback;
  }

  /// Loads institution logo emblem from bundled assets if available.
  static Future<pw.MemoryImage?> loadInstitutionEmblem() async {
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

  /// Official institutional header for multi-page A4 portrait & landscape PDFs.
  static pw.Widget buildInstitutionHeader({
    required pw.MemoryImage? logoImage,
    required String reportTitle,
    required String badgeLabel,
    required String badgeValue,
    required String metadataLine,
    required String generatedOn,
    required bool compact,
  }) {
    if (compact) {
      return pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 8),
        padding: const pw.EdgeInsets.only(bottom: 5),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: emerald, width: 1.0),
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
                color: emerald,
              ),
            ),
            pw.Text(
              '${safeText(reportTitle)} | ${safeText(badgeValue)}',
              style: const pw.TextStyle(fontSize: 8, color: slateMuted),
            ),
          ],
        ),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: pw.BoxDecoration(
            color: emerald,
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logoImage != null)
                pw.Container(
                  width: 40,
                  height: 40,
                  padding: const pw.EdgeInsets.all(3),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                )
              else
                pw.Container(
                  width: 40,
                  height: 40,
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
                      color: emerald,
                    ),
                  ),
                ),
              pw.SizedBox(width: 12),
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
                    pw.SizedBox(height: 2),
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
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: pw.BoxDecoration(
                  color: const PdfColor(0.18, 0.38, 0.14),
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: gold, width: 0.8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      safeText(badgeLabel).toUpperCase(),
                      style: const pw.TextStyle(
                        fontSize: 6.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor(0.99, 0.90, 0.54),
                      ),
                    ),
                    pw.Text(
                      safeText(badgeValue),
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
        pw.SizedBox(height: 6),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: pw.BoxDecoration(
            color: emeraldLight,
            borderRadius: pw.BorderRadius.circular(5),
            border: pw.Border.all(color: border, width: 0.6),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  safeText(reportTitle).toUpperCase(),
                  style: const pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: emerald,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Text(
                'Generated: $generatedOn',
                style: const pw.TextStyle(fontSize: 7.5, color: slateMuted),
              ),
            ],
          ),
        ),
        if (metadataLine.trim().isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Text(
            safeText(metadataLine),
            style: const pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: slateDark,
            ),
          ),
        ],
        pw.SizedBox(height: 8),
      ],
    );
  }

  static pw.Widget buildStatTile(
    String label,
    String value, {
    bool highlight = false,
    bool warn = false,
  }) {
    final bg = warn ? dangerBg : (highlight ? emeraldLight : emeraldTint);
    final valColor = warn ? danger : (highlight ? emerald : slateDark);
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: pw.BoxDecoration(
          color: bg,
          borderRadius: pw.BorderRadius.circular(5),
          border: pw.Border.all(color: border, width: 0.6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              safeText(value),
              style: pw.TextStyle(
                fontSize: 11.5,
                fontWeight: pw.FontWeight.bold,
                color: valColor,
              ),
            ),
            pw.SizedBox(height: 1.5),
            pw.Text(
              safeText(label),
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7.5, color: slateMuted),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget buildTableHeader(
    String text, {
    bool alignLeft = false,
    PdfColor textColor = PdfColors.white,
    double fontSize = 7.8,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      child: pw.Align(
        alignment: alignLeft ? pw.Alignment.centerLeft : pw.Alignment.center,
        child: pw.Text(
          safeText(text),
          textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: pw.FontWeight.bold,
            color: textColor,
          ),
        ),
      ),
    );
  }

  static pw.Widget buildTableCell(
    String text, {
    bool alignLeft = false,
    bool bold = false,
    PdfColor color = slateDark,
    double fontSize = 7.8,
    PdfColor? backgroundColor,
  }) {
    final child = pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: pw.Align(
        alignment: alignLeft ? pw.Alignment.centerLeft : pw.Alignment.center,
        child: pw.Text(
          safeText(text),
          textAlign: alignLeft ? pw.TextAlign.left : pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color,
          ),
        ),
      ),
    );
    if (backgroundColor == null) return child;
    return pw.Container(color: backgroundColor, child: child);
  }

  static pw.Widget buildSignaturesBlock(List<String> labels) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 18),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: labels
            .map(
              (label) => pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Container(width: 155, height: 0.8, color: slateMuted),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    safeText(label),
                    style: const pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: slateDark,
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  static pw.Widget buildFooter(pw.Context context, {String? generatedOn}) {
    final leftText = generatedOn != null
        ? 'AL FATAH INTEGRATED DARS | Masjidul Fatah, Pulamanthole | Generated: $generatedOn'
        : 'AL FATAH INTEGRATED DARS | Masjidul Fatah, Pulamanthole';
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 5),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: border, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            safeText(leftText),
            style: const pw.TextStyle(fontSize: 7, color: slateMuted),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: slateMuted,
            ),
          ),
        ],
      ),
    );
  }

  /// Cross-platform PDF export:
  /// - `downloadOrShare == true`: `Printing.sharePdf` (Web direct file download / Android share sheet)
  /// - `downloadOrShare == false`: `Printing.layoutPdf` (Web Print/PDF dialog / Android Print & Save PDF preview)
  static Future<void> dispatchPdf({
    required Uint8List bytes,
    required String fileName,
    required PdfPageFormat format,
    required bool downloadOrShare,
  }) async {
    if (downloadOrShare) {
      await Printing.sharePdf(bytes: bytes, filename: fileName);
    } else {
      await Printing.layoutPdf(
        name: fileName,
        format: format,
        usePrinterSettings: true,
        onLayout: (_) async => bytes,
      );
    }
  }

  /// Conduct badge label matching the in-app Monthly Activity & Sulook UI.
  static String conductBadgeLabel(double score, {bool monthly = true}) {
    final scope = monthly ? 'Monthly ' : '';
    if (score >= 90) return 'Excellent ${scope}Conduct';
    if (score >= 75) return 'Very Good ${scope}Conduct';
    if (score >= 60) return 'Good ${scope}Conduct';
    return 'Needs Improvement';
  }

  static PdfColor _progressColorFor(double? percent) {
    if (percent == null) return slateMuted;
    return percent >= 75.0 ? emeraldProgress : amberProgress;
  }

  /// Renders horizontal segments joined by crisp circular vector bullet dots
  /// so built-in Helvetica never logs Unicode glyph warnings.
  static pw.Widget buildDotTextLine(
    List<String> parts, {
    required double fontSize,
    required PdfColor color,
    bool bold = false,
  }) {
    final cleaned = parts.map(safeText).where((p) => p.isNotEmpty).toList();
    if (cleaned.isEmpty) return pw.SizedBox();
    final dotSize = (fontSize * 0.28).clamp(1.8, 2.8);
    final children = <pw.Widget>[];
    for (var i = 0; i < cleaned.length; i++) {
      if (i > 0) {
        children.add(
          pw.Container(
            width: dotSize,
            height: dotSize,
            margin: const pw.EdgeInsets.symmetric(horizontal: 3.5),
            decoration: pw.BoxDecoration(
              color: color,
              shape: pw.BoxShape.circle,
            ),
          ),
        );
      }
      children.add(
        pw.Text(
          cleaned[i],
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color,
          ),
        ),
      );
    }
    return pw.Wrap(
      crossAxisAlignment: pw.WrapCrossAlignment.center,
      runSpacing: 1.5,
      children: children,
    );
  }

  /// Rounded horizontal progress bar using proportional flex segments so
  /// rounded caps render cleanly across every PDF viewer.
  static pw.Widget buildHorizontalProgressBar({
    required double? percent,
    required PdfColor fillColor,
    PdfColor trackColor = barTrack,
    double height = 7,
    double radius = 4,
  }) {
    final safePct = (percent ?? 0.0).clamp(0.0, 100.0);
    final filledFlex = (safePct * 10).round().clamp(0, 1000);
    if (filledFlex <= 0) {
      return pw.Container(
        height: height,
        decoration: pw.BoxDecoration(
          color: trackColor,
          borderRadius: pw.BorderRadius.circular(radius),
        ),
      );
    }
    if (filledFlex >= 1000) {
      return pw.Container(
        height: height,
        decoration: pw.BoxDecoration(
          color: fillColor,
          borderRadius: pw.BorderRadius.circular(radius),
        ),
      );
    }
    return pw.Container(
      height: height,
      decoration: pw.BoxDecoration(
        color: trackColor,
        borderRadius: pw.BorderRadius.circular(radius),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: filledFlex,
            child: pw.Container(
              height: height,
              decoration: pw.BoxDecoration(
                color: fillColor,
                borderRadius: pw.BorderRadius.circular(radius),
              ),
            ),
          ),
          pw.Expanded(
            flex: 1000 - filledFlex,
            child: pw.SizedBox(height: height),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildProgressMetricRow({
    required String label,
    List<String>? subParts,
    required String valueLabel,
    required double? percent,
    bool compact = false,
    bool dense = false,
  }) {
    final fillColor = _progressColorFor(percent);
    final isNotRecorded = valueLabel == 'Not Recorded';
    final valueColor = percent == null || isNotRecorded ? slateMuted : fillColor;
    final barWidth = compact ? 70.0 : 188.0;
    final valueWidth = compact ? 50.0 : 58.0;
    final labelSize = compact ? 7.8 : (dense ? 8.6 : 9.0);
    final valueSize = isNotRecorded ? (compact ? 6.4 : 7.4) : labelSize;
    final subSize = compact ? 6.3 : (dense ? 6.9 : 7.3);

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                safeText(label),
                style: pw.TextStyle(
                  fontSize: labelSize,
                  fontWeight: pw.FontWeight.bold,
                  color: slateDark,
                ),
              ),
              if (subParts != null && subParts.isNotEmpty) ...[
                pw.SizedBox(height: dense ? 1.0 : 1.5),
                buildDotTextLine(
                  subParts,
                  fontSize: subSize,
                  color: slateMuted,
                ),
              ],
            ],
          ),
        ),
        pw.SizedBox(width: compact ? 4 : 8),
        pw.SizedBox(
          width: valueWidth,
          child: pw.Text(
            safeText(valueLabel),
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              fontSize: valueSize,
              fontWeight: pw.FontWeight.bold,
              color: valueColor,
            ),
          ),
        ),
        pw.SizedBox(width: compact ? 6 : 10),
        pw.SizedBox(
          width: barWidth,
          child: buildHorizontalProgressBar(
            percent: percent,
            fillColor: fillColor,
            height: compact ? 5.8 : (dense ? 6.5 : 7.0),
            radius: compact ? 3.5 : 4.0,
          ),
        ),
      ],
    );
  }

  /// Renders the 3 visual Monthly Activity & Sulook rounded progress-bar cards:
  /// 1) SPIRITUAL ROUTINE CONSISTENCY (%)
  /// 2) MONTHLY CLASS PERFORMANCE AVERAGE (%)
  /// 3) MONTHLY SULOOK AVERAGE Highlight Box (#F0F7F2 bg, #D1E5D7 border)
  static List<pw.Widget> buildActivitySulookCards({
    required PdfActivitySulookSummary summary,
    required String emptyMessage,
    bool isMonthly = true,
    bool sideBySideTopCards = false,
    bool showWeeklyRemarks = true,
    bool dense = false,
  }) {
    if (!summary.hasAnyData) {
      return [
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: cardSurface,
            borderRadius: pw.BorderRadius.circular(10),
            border: pw.Border.all(color: cardBorder, width: 0.7),
          ),
          child: pw.Text(
            safeText(emptyMessage),
            style: const pw.TextStyle(fontSize: 8.5, color: slateMuted),
          ),
        ),
      ];
    }

    final compact = sideBySideTopCards;
    final cardPad = compact ? 8.5 : (dense ? 8.5 : 11.0);
    final rowGap = compact ? 6.0 : (dense ? 5.5 : 8.0);
    final cardGap = dense ? 6.0 : 8.0;
    final titleGap = compact ? 7.0 : (dense ? 6.5 : 9.0);
    final footerTopGap = compact ? 6.0 : (dense ? 5.5 : 8.0);

    final card1 = pw.Container(
      padding: pw.EdgeInsets.all(cardPad),
      decoration: pw.BoxDecoration(
        color: cardSurface,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: cardBorder, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Text(
                  'SPIRITUAL ROUTINE CONSISTENCY (%)',
                  style: pw.TextStyle(
                    fontSize: compact ? 6.9 : 8.0,
                    fontWeight: pw.FontWeight.bold,
                    color: slateMuted,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              if (summary.daysLogged > 0)
                pw.Text(
                  '${summary.daysLogged} ${summary.daysLogged == 1 ? 'Day' : 'Days'} Logged',
                  style: pw.TextStyle(
                    fontSize: compact ? 6.6 : 7.5,
                    fontWeight: pw.FontWeight.bold,
                    color: emeraldProgress,
                  ),
                ),
            ],
          ),
          pw.SizedBox(height: titleGap),
          if (summary.daysLogged > 0) ...[
            for (var i = 0; i < summary.routines.length; i++) ...[
              if (i > 0) pw.SizedBox(height: rowGap),
              _buildProgressMetricRow(
                label: summary.routines[i].label,
                subParts: summary.routines[i].subParts,
                valueLabel: summary.routines[i].percent != null
                    ? '${summary.routines[i].percent!.toStringAsFixed(0)}%'
                    : (summary.routines[i].medicalCount > 0
                        ? 'Excused'
                        : 'Not Recorded'),
                percent: summary.routines[i].percent,
                compact: compact,
                dense: dense,
              ),
            ],
            pw.SizedBox(height: footerTopGap),
            pw.Container(
              padding: pw.EdgeInsets.only(top: compact ? 4 : 5),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(color: cardBorder, width: 0.5),
                ),
              ),
              child: buildDotTextLine(
                const [
                  'Scoring: Done 100%',
                  'Partial 50%',
                  'Absent 0%',
                  'Medical Excused',
                ],
                fontSize: compact ? 6.0 : 7.2,
                color: slateMuted,
              ),
            ),
          ] else
            pw.Text(
              'No daily spiritual routine entries logged in this period.',
              style: pw.TextStyle(
                fontSize: compact ? 7.2 : 8.0,
                color: slateMuted,
              ),
            ),
        ],
      ),
    );

    final classPerfTitle = isMonthly
        ? 'MONTHLY CLASS PERFORMANCE AVERAGE (%)'
        : 'CLASS PERFORMANCE AVERAGE (%)';

    final card2 = pw.Container(
      padding: pw.EdgeInsets.all(cardPad),
      decoration: pw.BoxDecoration(
        color: cardSurface,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: cardBorder, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Text(
                  classPerfTitle,
                  style: pw.TextStyle(
                    fontSize: compact ? 6.9 : 8.0,
                    fontWeight: pw.FontWeight.bold,
                    color: slateMuted,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              if (summary.combinedClassAvg != null)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: pillGreenBg,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Text(
                    'Avg ${summary.combinedClassAvg!.toStringAsFixed(1)}%',
                    style: pw.TextStyle(
                      fontSize: compact ? 6.4 : 7.2,
                      fontWeight: pw.FontWeight.bold,
                      color: emeraldProgress,
                    ),
                  ),
                ),
            ],
          ),
          pw.SizedBox(height: titleGap),
          if (summary.daysLogged > 0) ...[
            _buildProgressMetricRow(
              label: 'Active',
              valueLabel: summary.activeAvg != null
                  ? '${summary.activeAvg!.toStringAsFixed(1)}%'
                  : 'Not Recorded',
              percent: summary.activeAvg,
              compact: compact,
              dense: dense,
            ),
            pw.SizedBox(height: rowGap),
            _buildProgressMetricRow(
              label: 'Discipline',
              valueLabel: summary.disciplineAvg != null
                  ? '${summary.disciplineAvg!.toStringAsFixed(1)}%'
                  : 'Not Recorded',
              percent: summary.disciplineAvg,
              compact: compact,
              dense: dense,
            ),
            pw.SizedBox(height: rowGap),
            _buildProgressMetricRow(
              label: 'Previous Lesson',
              valueLabel: summary.prevLessonAvg != null
                  ? '${summary.prevLessonAvg!.toStringAsFixed(1)}%'
                  : 'Not Recorded',
              percent: summary.prevLessonAvg,
              compact: compact,
              dense: dense,
            ),
            pw.SizedBox(height: footerTopGap),
            pw.Container(
              padding: pw.EdgeInsets.only(top: compact ? 4 : 5),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(color: cardBorder, width: 0.5),
                ),
              ),
              child: buildDotTextLine(
                const [
                  'Scores out of 100',
                  'Emerald >= 75%',
                  'Amber < 75%',
                ],
                fontSize: compact ? 6.0 : 7.2,
                color: slateMuted,
              ),
            ),
          ] else
            pw.Text(
              'No daily class performance marks logged in this period.',
              style: pw.TextStyle(
                fontSize: compact ? 7.2 : 8.0,
                color: slateMuted,
              ),
            ),
        ],
      ),
    );

    final sulookScore = summary.sulookAvg;
    final sulookTitle =
        isMonthly ? 'MONTHLY SULOOK AVERAGE' : 'OVERALL SULOOK AVERAGE';
    final sulookPercentText = sulookScore != null
        ? '${sulookScore.toStringAsFixed(1)}% (${summary.sulookWeekCount} ${summary.sulookWeekCount == 1 ? 'Week' : 'Weeks'})'
        : 'Not Recorded';
    final sulookBarColor =
        sulookScore != null && sulookScore < 60.0 ? amberProgress : emeraldProgress;
    final sulookConductText = sulookScore != null
        ? conductBadgeLabel(sulookScore, monthly: isMonthly)
        : 'Pending Evaluation';
    final sulookPillBg = sulookScore == null
        ? barTrack
        : (sulookScore >= 60.0 ? pillGreenBg : amberBg);
    final sulookPillFg = sulookScore == null
        ? slateMuted
        : (sulookScore >= 60.0 ? emeraldProgress : amberFg);

    final card3 = pw.Container(
      padding: pw.EdgeInsets.all(compact || dense ? 8.5 : 11.0),
      decoration: pw.BoxDecoration(
        color: sulookBg,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: sulookBorder, width: 0.9),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Row(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.Container(
                    width: 8,
                    height: 8,
                    decoration: pw.BoxDecoration(
                      color: amberBg,
                      shape: pw.BoxShape.circle,
                      border: pw.Border.all(color: amberProgress, width: 0.9),
                    ),
                    child: pw.Center(
                      child: pw.Container(
                        width: 3.5,
                        height: 3.5,
                        decoration: const pw.BoxDecoration(
                          color: amberProgress,
                          shape: pw.BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 6),
                  pw.Text(
                    sulookTitle,
                    style: pw.TextStyle(
                      fontSize: compact ? 7.3 : 8.2,
                      fontWeight: pw.FontWeight.bold,
                      color: slateMuted,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
              pw.Text(
                sulookPercentText,
                style: pw.TextStyle(
                  fontSize: compact ? 9.2 : 10.5,
                  fontWeight: pw.FontWeight.bold,
                  color: sulookScore != null ? emeraldProgress : slateMuted,
                ),
              ),
            ],
          ),
          if (sulookScore != null) ...[
            pw.SizedBox(height: compact || dense ? 6 : 8),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Expanded(
                  child: buildHorizontalProgressBar(
                    percent: sulookScore,
                    fillColor: sulookBarColor,
                    trackColor: sulookTrack,
                    height: compact ? 7.5 : (dense ? 7.8 : 8.5),
                    radius: 4.5,
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Container(
                  padding: pw.EdgeInsets.symmetric(
                    horizontal: compact ? 8 : 10,
                    vertical: compact ? 2.5 : 3.5,
                  ),
                  decoration: pw.BoxDecoration(
                    color: sulookPillBg,
                    borderRadius: pw.BorderRadius.circular(12),
                    border: pw.Border.all(color: sulookBorder, width: 0.5),
                  ),
                  child: pw.Text(
                    sulookConductText,
                    style: pw.TextStyle(
                      fontSize: compact ? 7.2 : 8.0,
                      fontWeight: pw.FontWeight.bold,
                      color: sulookPillFg,
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            pw.SizedBox(height: 5),
            pw.Text(
              'No weekly Sulook evaluations logged for this period yet.',
              style: const pw.TextStyle(fontSize: 7.8, color: slateMuted),
            ),
          ],
          if (showWeeklyRemarks && summary.weeklyRemarksNotes.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.only(top: 5),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(color: sulookBorder, width: 0.5),
                ),
              ),
              child: pw.Text(
                safeText(
                  'Mudarris Remarks: ${summary.weeklyRemarksNotes.join(' | ')}',
                ),
                style: pw.TextStyle(
                  fontSize: compact ? 6.8 : 7.4,
                  color: slateDark,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (sideBySideTopCards) {
      return [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: card1),
            pw.SizedBox(width: 8),
            pw.Expanded(child: card2),
          ],
        ),
        pw.SizedBox(height: 6),
        card3,
      ];
    }

    return [
      card1,
      pw.SizedBox(height: cardGap),
      card2,
      pw.SizedBox(height: cardGap),
      card3,
    ];
  }
}

/// Reusable dual action buttons (`Print / Save PDF` and `Download / Share PDF`)
/// shared cleanly across Daily Report PDF & Exam Marks PDF export modals.
class PdfExportActionButtons extends StatelessWidget {
  final bool isBusy;
  final VoidCallback onPrimaryTap;
  final VoidCallback onSecondaryTap;

  const PdfExportActionButtons({
    super.key,
    required this.isBusy,
    required this.onPrimaryTap,
    required this.onSecondaryTap,
  });

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  @override
  Widget build(BuildContext context) {
    if (isBusy) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: _emeraldMint,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: _forestGreen,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Preparing official PDF...',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _forestGreen,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: onPrimaryTap,
          icon: const Icon(
            kIsWeb ? Icons.download_rounded : Icons.print_rounded,
            size: 19,
          ),
          label: Text(
            kIsWeb ? 'Download PDF' : 'Print / Preview PDF',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _forestGreen,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 0,
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onSecondaryTap,
          icon: const Icon(
            kIsWeb ? Icons.print_rounded : Icons.share_rounded,
            size: 18,
          ),
          label: Text(
            kIsWeb ? 'Print / Preview Dialog' : 'Share / Save PDF',
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _forestGreen,
            ),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: _forestGreen,
            side: BorderSide(
              color: _forestGreen.withValues(alpha: 0.45),
              width: 1.3,
            ),
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            backgroundColor: AppTheme.bgLight,
          ),
        ),
      ],
    );
  }
}
