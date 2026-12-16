import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import '../core/app_theme.dart';
import '../models/mark_model.dart';
import '../models/student_model.dart';
import '../services/mark_service.dart';
import '../services/marks_pdf_service.dart';
import '../services/pdf_common_utils.dart';

/// Modal export sheet for Exam Mark Sheets (Batch/Audit result table OR
/// Single Student Mark Card) across Admin & Teacher Student Marks screens.
class MarksPdfExportSheet extends StatefulWidget {
  final String title;
  final String examCategoryLabel;
  final String examName;
  final String subjectName;
  final String batchName;
  final DateTime examDate;
  final String maxMarksLabel;
  final List<BatchMarkPdfRow> batchRows;
  final bool includeSubjectColumn;
  final StudentModel? singleStudent;
  final bool canSwitchToSingleCard;

  const MarksPdfExportSheet({
    super.key,
    required this.title,
    required this.examCategoryLabel,
    required this.examName,
    required this.subjectName,
    required this.batchName,
    required this.examDate,
    required this.maxMarksLabel,
    required this.batchRows,
    this.includeSubjectColumn = false,
    this.singleStudent,
    this.canSwitchToSingleCard = false,
  });

  /// Opens sheet for Batch marks OR Admin Audit filtered marks.
  static Future<void> showBatchSheet(
    BuildContext context, {
    required String examCategoryLabel,
    required String examName,
    required String subjectName,
    required String batchName,
    required DateTime examDate,
    required String maxMarksLabel,
    required List<BatchMarkPdfRow> rows,
    bool includeSubjectColumn = false,
    StudentModel? matchedSingleStudent,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MarksPdfExportSheet(
        title: 'Download / Print Marks PDF',
        examCategoryLabel: examCategoryLabel,
        examName: examName,
        subjectName: subjectName,
        batchName: batchName,
        examDate: examDate,
        maxMarksLabel: maxMarksLabel,
        batchRows: rows,
        includeSubjectColumn: includeSubjectColumn,
        singleStudent: matchedSingleStudent,
        canSwitchToSingleCard: matchedSingleStudent != null,
      ),
    );
  }

  /// Opens sheet for Single Student Mark Card PDF (fetches all marks for student).
  static Future<void> showSingleStudentSheet(
    BuildContext context, {
    required StudentModel student,
    String examLabel = 'Mark_Card',
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MarksPdfExportSheet(
        title: 'Download / Print Student Mark Card',
        examCategoryLabel: 'All Recorded Examinations',
        examName: examLabel,
        subjectName: 'All Subjects',
        batchName:
            student.batchName.isNotEmpty ? student.batchName : 'Student',
        examDate: DateTime.now(),
        maxMarksLabel: 'As Evaluated',
        batchRows: const [],
        singleStudent: student,
        canSwitchToSingleCard: false,
      ),
    );
  }

  @override
  State<MarksPdfExportSheet> createState() => _MarksPdfExportSheetState();
}

class _MarksPdfExportSheetState extends State<MarksPdfExportSheet> {
  BatchMarksSortMode _sortMode = BatchMarksSortMode.byRank;
  late bool _exportSingleCard;
  bool _isGenerating = false;

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  @override
  void initState() {
    super.initState();
    _exportSingleCard = widget.batchRows.isEmpty && widget.singleStudent != null;
  }

  String get _fileName {
    if (_exportSingleCard && widget.singleStudent != null) {
      return MarksPdfService.buildSingleStudentFileName(
        student: widget.singleStudent!,
        examLabel: 'Mark_Card',
      );
    }
    return MarksPdfService.buildBatchFileName(
      batchName: widget.batchName,
      examName: widget.examName,
    );
  }

  Future<void> _export({required bool downloadOrShare}) async {
    if (_isGenerating) return;
    if (!_exportSingleCard && widget.batchRows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No marks available to export for this filter.'),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isGenerating = true);
    final messenger = ScaffoldMessenger.of(context);
    final fileName = _fileName;

    try {
      final Uint8List pdfBytes;
      if (_exportSingleCard && widget.singleStudent != null) {
        final List<MarkModel> studentMarks =
            await MarkService().fetchStudentMarks(widget.singleStudent!.studentId);
        pdfBytes = await MarksPdfService.generateSingleStudentMarksPdf(
          student: widget.singleStudent!,
          marks: studentMarks,
        );
      } else {
        pdfBytes = await MarksPdfService.generateBatchMarksPdf(
          examCategoryLabel: widget.examCategoryLabel,
          examName: widget.examName,
          subjectName: widget.subjectName,
          batchName: widget.batchName,
          examDate: widget.examDate,
          maxMarksLabel: widget.maxMarksLabel,
          rows: widget.batchRows,
          sortMode: _sortMode,
          includeSubjectColumn: widget.includeSubjectColumn,
        );
      }

      await PdfCommonUtils.dispatchPdf(
        bytes: pdfBytes,
        fileName: fileName,
        format: PdfPageFormat.a4,
        downloadOrShare: downloadOrShare,
      );

      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Marks PDF ready: $fileName'),
          backgroundColor: _forestGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Could not generate Marks PDF: $e'),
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
    final evaluatedCount =
        widget.batchRows.where((r) => !r.isPending).length;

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
                              widget.title,
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              '${widget.batchName} • ${widget.examName}',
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
                  const SizedBox(height: 14),

                  // Summary Box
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
                        Text(
                          _exportSingleCard && widget.singleStudent != null
                              ? 'Student: ${widget.singleStudent!.name}'
                              : 'Exam Category: ${widget.examCategoryLabel}',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _exportSingleCard && widget.singleStudent != null
                              ? 'Includes all Internal exams (with Internal Exam Average %) & separated External qualifications.'
                              : 'Subject: ${widget.subjectName} • Date: ${DateFormat('dd MMM yyyy').format(widget.examDate)} • Evaluated: $evaluatedCount / ${widget.batchRows.length}',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (widget.canSwitchToSingleCard &&
                      widget.singleStudent != null) ...[
                    Text(
                      'REPORT LAYOUT',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Filtered Sheet'),
                            selected: !_exportSingleCard,
                            selectedColor: _emeraldMint,
                            onSelected: _isGenerating
                                ? null
                                : (_) =>
                                    setState(() => _exportSingleCard = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Student Mark Card'),
                            selected: _exportSingleCard,
                            selectedColor: _emeraldMint,
                            onSelected: _isGenerating
                                ? null
                                : (_) =>
                                    setState(() => _exportSingleCard = true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],

                  if (!_exportSingleCard) ...[
                    Text(
                      'SORT STUDENT TABLE BY',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildSortPill(
                            mode: BatchMarksSortMode.byRank,
                            label: 'By Rank (Highest First)',
                            icon: Icons.emoji_events_outlined,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildSortPill(
                            mode: BatchMarksSortMode.byRollNo,
                            label: 'By Roll No',
                            icon: Icons.format_list_numbered_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],

                  Text(
                    'File: $_fileName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppTheme.textMuted,
                    ),
                  ),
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

  Widget _buildSortPill({
    required BatchMarksSortMode mode,
    required String label,
    required IconData icon,
  }) {
    final selected = _sortMode == mode;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isGenerating ? null : () => setState(() => _sortMode = mode),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? _emeraldMint : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? _forestGreen : AppTheme.borderLight,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? _forestGreen : AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? _forestGreen : AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
