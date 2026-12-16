import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';
import '../models/student_daily_report_model.dart';
import '../models/student_weekly_sulook_model.dart';
import '../services/daily_report_pdf_service.dart';
import '../services/pdf_common_utils.dart';

/// Modal bottom sheet allowing Admin & Teachers to export Daily Activity &
/// Weekly Sulook reports as PDF (Selected Date, Selected Month Summary, or
/// Selected Week Sulook Sheet).
class DailyReportPdfSheet extends StatefulWidget {
  final DateTime selectedDate;
  final DateTime selectedWeekEnd;
  final String? selectedBatchId;
  final String batchLabel;
  final bool initiallyWeeklyTab;
  final List<StudentDailyReportModel> allDailyReports;
  final List<StudentWeeklySulookModel> allWeeklyReports;

  const DailyReportPdfSheet({
    super.key,
    required this.selectedDate,
    required this.selectedWeekEnd,
    required this.selectedBatchId,
    required this.batchLabel,
    required this.initiallyWeeklyTab,
    required this.allDailyReports,
    required this.allWeeklyReports,
  });

  static Future<void> show(
    BuildContext context, {
    required DateTime selectedDate,
    required DateTime selectedWeekEnd,
    required String? selectedBatchId,
    required String batchLabel,
    required bool initiallyWeeklyTab,
    required List<StudentDailyReportModel> allDailyReports,
    required List<StudentWeeklySulookModel> allWeeklyReports,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DailyReportPdfSheet(
        selectedDate: selectedDate,
        selectedWeekEnd: selectedWeekEnd,
        selectedBatchId: selectedBatchId,
        batchLabel: batchLabel,
        initiallyWeeklyTab: initiallyWeeklyTab,
        allDailyReports: allDailyReports,
        allWeeklyReports: allWeeklyReports,
      ),
    );
  }

  @override
  State<DailyReportPdfSheet> createState() => _DailyReportPdfSheetState();
}

class _DailyReportPdfSheetState extends State<DailyReportPdfSheet> {
  late DailyReportPdfMode _mode;
  bool _isGenerating = false;

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  @override
  void initState() {
    super.initState();
    _mode = widget.initiallyWeeklyTab
        ? DailyReportPdfMode.weeklySulook
        : DailyReportPdfMode.selectedDate;
  }

  bool _matchesBatch(String batchId) {
    final filter = widget.selectedBatchId;
    if (filter == null || filter.isEmpty) return true;
    return batchId == filter;
  }

  List<StudentDailyReportModel> get _selectedDateDaily =>
      widget.allDailyReports.where((r) {
        final dateKey = DateFormat('yyyy-MM-dd').format(widget.selectedDate);
        return r.date == dateKey && _matchesBatch(r.batchId);
      }).toList();

  List<StudentWeeklySulookModel> get _selectedWeekSulook =>
      widget.allWeeklyReports.where((w) {
        final weekKey = DateFormat('yyyy-MM-dd').format(widget.selectedWeekEnd);
        return w.weekEndDate == weekKey && _matchesBatch(w.batchId);
      }).toList();

  List<StudentDailyReportModel> get _selectedMonthDaily =>
      widget.allDailyReports.where((r) {
        final monthKey = DateFormat('yyyy-MM').format(widget.selectedDate);
        return r.date.startsWith(monthKey) && _matchesBatch(r.batchId);
      }).toList();

  List<StudentWeeklySulookModel> get _selectedMonthSulook =>
      widget.allWeeklyReports.where((w) {
        final monthKey = DateFormat('yyyy-MM').format(widget.selectedDate);
        return w.weekEndDate.startsWith(monthKey) && _matchesBatch(w.batchId);
      }).toList();

  bool get _hasRecordsForSelectedMode {
    switch (_mode) {
      case DailyReportPdfMode.selectedDate:
        return _selectedDateDaily.isNotEmpty;
      case DailyReportPdfMode.monthlySummary:
        return _selectedMonthDaily.isNotEmpty || _selectedMonthSulook.isNotEmpty;
      case DailyReportPdfMode.weeklySulook:
        return _selectedWeekSulook.isNotEmpty;
    }
  }

  Future<void> _export({required bool downloadOrShare}) async {
    if (_isGenerating) return;
    if (!_hasRecordsForSelectedMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No records found for the selected period & batch.'),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isGenerating = true);
    final messenger = ScaffoldMessenger.of(context);
    final fileName = DailyReportPdfService.buildFileName(
      mode: _mode,
      selectedDate: widget.selectedDate,
      selectedWeekEnd: widget.selectedWeekEnd,
      batchName: widget.batchLabel,
    );
    final format = DailyReportPdfService.pageFormatFor(_mode);

    try {
      final Uint8List pdfBytes;
      switch (_mode) {
        case DailyReportPdfMode.selectedDate:
          pdfBytes = await DailyReportPdfService.generateSelectedDatePdf(
            selectedDate: widget.selectedDate,
            selectedWeekEnd: widget.selectedWeekEnd,
            batchName: widget.batchLabel,
            dailyReports: _selectedDateDaily,
            weekSulookReports: _selectedWeekSulook,
          );
          break;
        case DailyReportPdfMode.monthlySummary:
          pdfBytes = await DailyReportPdfService.generateMonthlySummaryPdf(
            month: DateTime(widget.selectedDate.year, widget.selectedDate.month),
            batchName: widget.batchLabel,
            monthDailyReports: _selectedMonthDaily,
            monthSulookReports: _selectedMonthSulook,
          );
          break;
        case DailyReportPdfMode.weeklySulook:
          pdfBytes = await DailyReportPdfService.generateWeeklySulookPdf(
            weekEndDate: widget.selectedWeekEnd,
            batchName: widget.batchLabel,
            weeklyReports: _selectedWeekSulook,
          );
          break;
      }

      await PdfCommonUtils.dispatchPdf(
        bytes: pdfBytes,
        fileName: fileName,
        format: format,
        downloadOrShare: downloadOrShare,
      );

      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text('PDF ready: $fileName'),
          backgroundColor: _forestGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Could not generate Daily Report PDF: $e'),
            backgroundColor: AppTheme.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateDisplay = DateFormat('dd MMM yyyy').format(widget.selectedDate);
    final monthDisplay = DateFormat('MMMM yyyy').format(widget.selectedDate);
    final weekStart = widget.selectedWeekEnd.subtract(const Duration(days: 6));
    final weekDisplay =
        '${DateFormat('dd MMM').format(weekStart)} - ${DateFormat('dd MMM yyyy').format(widget.selectedWeekEnd)}';

    final dateCount = _selectedDateDaily.length;
    final monthDailyCount = _selectedMonthDaily.length;
    final monthSulookCount = _selectedMonthSulook.length;
    final weekCount = _selectedWeekSulook.length;
    final fileName = DailyReportPdfService.buildFileName(
      mode: _mode,
      selectedDate: widget.selectedDate,
      selectedWeekEnd: widget.selectedWeekEnd,
      batchName: widget.batchLabel,
    );

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 16, 12, 12),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _emeraldMint,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.picture_as_pdf_rounded,
                          color: _forestGreen,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Print / Download Daily Report',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              'Batch: ${widget.batchLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed:
                            _isGenerating ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, size: 20),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'CHOOSE REPORT FORMAT',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),

                  _buildOptionTile(
                    mode: DailyReportPdfMode.selectedDate,
                    title: "Selected Date's Batch Report ($dateDisplay)",
                    subtitle:
                        "$dateCount daily log(s) + that week's Sulook scores",
                  ),
                  const SizedBox(height: 8),
                  _buildOptionTile(
                    mode: DailyReportPdfMode.monthlySummary,
                    title: "Selected Month's Summary Sheet ($monthDisplay)",
                    subtitle:
                        '$monthDailyCount daily log(s) • $monthSulookCount weekly Sulook log(s)',
                  ),
                  const SizedBox(height: 8),
                  _buildOptionTile(
                    mode: DailyReportPdfMode.weeklySulook,
                    title: 'Weekly Sulook Evaluation Sheet ($weekDisplay)',
                    subtitle: '$weekCount student evaluation(s)',
                  ),
                  const SizedBox(height: 12),

                  Text(
                    'File: $fileName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  if (!_hasRecordsForSelectedMode) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'No submitted records match this selection yet.',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

                  PdfExportActionButtons(
                    isBusy: _isGenerating,
                    onPrimaryTap: () => _export(downloadOrShare: kIsWeb),
                    onSecondaryTap: () => _export(downloadOrShare: !kIsWeb),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOptionTile({
    required DailyReportPdfMode mode,
    required String title,
    required String subtitle,
  }) {
    final selected = _mode == mode;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isGenerating ? null : () => setState(() => _mode = mode),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? _emeraldMint : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? _forestGreen : AppTheme.borderLight,
              width: selected ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected ? _forestGreen : AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? _forestGreen : Colors.grey.shade400,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
