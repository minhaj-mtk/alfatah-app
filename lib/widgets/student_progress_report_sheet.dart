import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../models/student_model.dart';
import '../providers/academic_provider.dart';
import '../services/student_progress_pdf_service.dart';

/// Prominent CTA button opening the Progress Report PDF scope picker & generator.
class DownloadProgressReportButton extends StatelessWidget {
  final StudentModel student;
  final bool onDarkBackground;
  final bool fullWidth;
  final String label;

  const DownloadProgressReportButton({
    super.key,
    required this.student,
    this.onDarkBackground = false,
    this.fullWidth = false,
    this.label = 'Download Full Progress Report (PDF)',
  });

  @override
  Widget build(BuildContext context) {
    final bgColor =
        onDarkBackground ? Colors.white : const Color(0xFF1D4314);
    final fgColor =
        onDarkBackground ? const Color(0xFF1D4314) : Colors.white;

    final button = ElevatedButton(
      onPressed: () => StudentProgressReportSheet.show(
        context,
        student: student,
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: Row(
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.picture_as_pdf_rounded, size: 18, color: fgColor),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: fgColor,
              ),
            ),
          ),
        ],
      ),
    );

    if (fullWidth) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}

/// Interactive scope-picker bottom sheet / dialog for generating and exporting
/// a student's official A4 Comprehensive Progress Report PDF.
class StudentProgressReportSheet extends StatefulWidget {
  final StudentModel student;

  const StudentProgressReportSheet({
    super.key,
    required this.student,
  });

  static Future<void> show(
    BuildContext context, {
    required StudentModel student,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StudentProgressReportSheet(student: student),
    );
  }

  @override
  State<StudentProgressReportSheet> createState() =>
      _StudentProgressReportSheetState();
}

enum _PdfExportAction { primary, secondary }

class _StudentProgressReportSheetState
    extends State<StudentProgressReportSheet> {
  bool _isAllTime = false;
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  ProgressReportSections _sections = const ProgressReportSections();
  bool _showMinSectionWarning = false;
  bool _isGenerating = false;

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  ProgressReportScope get _scope => _isAllTime
      ? ProgressReportScope.allTime()
      : ProgressReportScope.forMonth(_selectedMonth);

  void _stepMonth(int delta) {
    setState(() {
      _selectedMonth =
          DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
    });
  }

  void _toggleSection(
    bool currentValue,
    ProgressReportSections Function(bool nextValue) builder,
  ) {
    if (_isGenerating) return;
    if (currentValue && _sections.selectedCount <= 1) {
      setState(() => _showMinSectionWarning = true);
      return;
    }
    setState(() {
      _sections = builder(!currentValue);
      _showMinSectionWarning = false;
    });
  }

  Future<void> _exportPdf(_PdfExportAction action) async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);
    final messenger = ScaffoldMessenger.of(context);
    final classes =
        Provider.of<AcademicProvider>(context, listen: false).classes;
    final scope = _scope;
    final fileName =
        StudentProgressPdfService.buildFileName(widget.student, scope);

    try {
      final bundle = await StudentProgressPdfService.fetchBundle(
        student: widget.student,
        classes: classes,
      );
      final pdfBytes = await StudentProgressPdfService.generateProgressReportPdf(
        bundle: bundle,
        scope: scope,
        sections: _sections,
      );

      final bool useShareSheet =
          kIsWeb ? action == _PdfExportAction.primary : action == _PdfExportAction.secondary;

      if (useShareSheet) {
        await Printing.sharePdf(
          bytes: pdfBytes,
          filename: fileName,
        );
      } else {
        await Printing.layoutPdf(
          name: fileName,
          format: PdfPageFormat.a4,
          usePrinterSettings: true,
          onLayout: (_) async => pdfBytes,
        );
      }

      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Progress report ready: $fileName'),
          backgroundColor: _forestGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Could not generate progress report PDF: $e'),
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
    final monthLabel = DateFormat('MMMM yyyy').format(_selectedMonth);
    final fileName =
        StudentProgressPdfService.buildFileName(widget.student, _scope);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            margin: EdgeInsets.fromLTRB(12, 16, 12, 12 + bottomInset),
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

                  // Header Row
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
                              'Full Progress Report (PDF)',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              '${widget.student.name}${widget.student.batchName.isNotEmpty ? ' • ${widget.student.batchName}' : ''}',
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
                    'SELECT REPORT PERIOD',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Scope Card 1: Monthly Report
                  _buildScopeTile(
                    selected: !_isAllTime,
                    title: 'Monthly Progress Report',
                    subtitle:
                        'Attendance, Daily Routine, Class Avg & Sulook for selected month',
                    onTap: _isGenerating
                        ? null
                        : () => setState(() => _isAllTime = false),
                    trailing: !_isAllTime
                        ? Container(
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _forestGreen.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  onPressed: _isGenerating
                                      ? null
                                      : () => _stepMonth(-1),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                  visualDensity: VisualDensity.compact,
                                  color: _forestGreen,
                                ),
                                Expanded(
                                  child: Text(
                                    monthLabel,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: _isGenerating
                                      ? null
                                      : () => _stepMonth(1),
                                  icon: const Icon(Icons.chevron_right_rounded),
                                  visualDensity: VisualDensity.compact,
                                  color: _forestGreen,
                                ),
                              ],
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 10),

                  // Scope Card 2: All-Time / Academic Year
                  _buildScopeTile(
                    selected: _isAllTime,
                    title: 'All-Time / Academic Year',
                    subtitle:
                        'Full cumulative summary across all recorded dates & terms',
                    onTap: _isGenerating
                        ? null
                        : () => setState(() => _isAllTime = true),
                  ),
                  const SizedBox(height: 14),

                  // Included Sections Interactive Toggle Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Included Official Sections (A4 PDF)',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: _emeraldMint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${_sections.selectedCount} / 7',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: _forestGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tap sections to include or exclude from PDF',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _SelectableSectionChip(
                              label: 'Profile & Photo',
                              selected: _sections.includeProfile,
                              onTap: () => _toggleSection(
                                _sections.includeProfile,
                                (v) => _sections.copyWith(includeProfile: v),
                              ),
                            ),
                            _SelectableSectionChip(
                              label: 'Attendance & Subjects',
                              selected: _sections.includeAttendance,
                              onTap: () => _toggleSection(
                                _sections.includeAttendance,
                                (v) => _sections.copyWith(includeAttendance: v),
                              ),
                            ),
                            _SelectableSectionChip(
                              label: 'Routine & Sulook %',
                              selected: _sections.includeActivity,
                              onTap: () => _toggleSection(
                                _sections.includeActivity,
                                (v) => _sections.copyWith(includeActivity: v),
                              ),
                            ),
                            _SelectableSectionChip(
                              label: 'Internal Exam Marks',
                              selected: _sections.includeInternalMarks,
                              onTap: () => _toggleSection(
                                _sections.includeInternalMarks,
                                (v) => _sections.copyWith(
                                  includeInternalMarks: v,
                                ),
                              ),
                            ),
                            _SelectableSectionChip(
                              label: 'Projects & Tasks',
                              selected: _sections.includeProjects,
                              onTap: () => _toggleSection(
                                _sections.includeProjects,
                                (v) => _sections.copyWith(
                                  includeProjects: v,
                                ),
                              ),
                            ),
                            _SelectableSectionChip(
                              label: 'Achievements',
                              selected: _sections.includeAchievements,
                              onTap: () => _toggleSection(
                                _sections.includeAchievements,
                                (v) => _sections.copyWith(
                                  includeAchievements: v,
                                ),
                              ),
                            ),
                            _SelectableSectionChip(
                              label: 'Official Signatures',
                              selected: _sections.includeSignatures,
                              onTap: () => _toggleSection(
                                _sections.includeSignatures,
                                (v) => _sections.copyWith(
                                  includeSignatures: v,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_showMinSectionWarning) ...[
                          const SizedBox(height: 7),
                          Text(
                            'At least 1 section must remain selected.',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.danger,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          'File: $fileName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_isGenerating)
                    Container(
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
                            'Generating official A4 PDF...',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _forestGreen,
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    ElevatedButton.icon(
                      onPressed: () => _exportPdf(_PdfExportAction.primary),
                      icon: const Icon(
                        kIsWeb
                            ? Icons.download_rounded
                            : Icons.picture_as_pdf_rounded,
                        size: 19,
                      ),
                      label: Text(
                        kIsWeb ? 'Download PDF' : 'Preview & Save PDF',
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
                      onPressed: () => _exportPdf(_PdfExportAction.secondary),
                      icon: const Icon(
                        kIsWeb ? Icons.print_rounded : Icons.share_rounded,
                        size: 18,
                      ),
                      label: Text(
                        kIsWeb
                            ? 'Print / Preview PDF'
                            : 'Share PDF (WhatsApp / Files)',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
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
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScopeTile({
    required bool selected,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    Widget? trailing,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? _emeraldMint : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? _forestGreen : AppTheme.borderLight,
              width: selected ? 1.7 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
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
                    size: 22,
                  ),
                ],
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectableSectionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SelectableSectionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFE8F5E9) : Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected
                  ? const Color(0xFF1D4314).withValues(alpha: 0.45)
                  : AppTheme.borderLight,
              width: selected ? 1.2 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_rounded : Icons.add_rounded,
                size: 13.5,
                color: selected ? const Color(0xFF1D4314) : AppTheme.textMuted,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10.8,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? const Color(0xFF1D4314)
                      : AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
