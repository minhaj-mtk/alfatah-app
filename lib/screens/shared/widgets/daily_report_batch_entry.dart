import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/app_theme.dart';
import '../../../models/student_daily_report_model.dart';
import '../../../models/student_model.dart';

/// Holds the 3 Class Performance score controllers for one student row.
class DailyClassScoreControllers {
  final TextEditingController active = TextEditingController();
  final TextEditingController discipline = TextEditingController();
  final TextEditingController previousLesson = TextEditingController();

  bool get hasAnyInput =>
      active.text.trim().isNotEmpty ||
      discipline.text.trim().isNotEmpty ||
      previousLesson.text.trim().isNotEmpty;

  double? get activeScore => _parseValidScore(active.text);
  double? get disciplineScore => _parseValidScore(discipline.text);
  double? get previousLessonScore => _parseValidScore(previousLesson.text);

  bool get isCompleteAndValid =>
      activeScore != null &&
      disciplineScore != null &&
      previousLessonScore != null;

  double? get previewAverage {
    if (!isCompleteAndValid) return null;
    return ((activeScore! + disciplineScore! + previousLessonScore!) / 3.0)
        .clamp(0.0, 100.0);
  }

  static double? _parseValidScore(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed < 0 || parsed > 100) return null;
    return parsed;
  }

  void clear() {
    active.clear();
    discipline.clear();
    previousLesson.clear();
  }

  void dispose() {
    active.dispose();
    discipline.dispose();
    previousLesson.dispose();
  }
}

class _StatusOptionMeta {
  final String value;
  final String label;
  final IconData icon;
  final Color activeColor;
  final Color badgeBg;
  final Color badgeText;

  const _StatusOptionMeta({
    required this.value,
    required this.label,
    required this.icon,
    required this.activeColor,
    required this.badgeBg,
    required this.badgeText,
  });
}

const List<_StatusOptionMeta> _routineStatusOptions = [
  _StatusOptionMeta(
    value: 'Done',
    label: 'Done',
    icon: Icons.check_circle_outline,
    activeColor: Color(0xFF10B981),
    badgeBg: Color(0xFFD1FAE5),
    badgeText: Color(0xFF1B4332),
  ),
  _StatusOptionMeta(
    value: 'Partial',
    label: 'Partial',
    icon: Icons.contrast_rounded,
    activeColor: Color(0xFFD97706),
    badgeBg: Color(0xFFFEF3C7),
    badgeText: Color(0xFFB45309),
  ),
  _StatusOptionMeta(
    value: 'Absent',
    label: 'Absent',
    icon: Icons.cancel_outlined,
    activeColor: Color(0xFFDC2626),
    badgeBg: Color(0xFFFEE2E2),
    badgeText: Color(0xFFB91C1C),
  ),
  _StatusOptionMeta(
    value: 'Medical',
    label: 'Medical',
    icon: Icons.medical_services_outlined,
    activeColor: Color(0xFF2563EB),
    badgeBg: Color(0xFFDBEAFE),
    badgeText: Color(0xFF1D4ED8),
  ),
];

_StatusOptionMeta? _metaForStatus(String? status) {
  if (status == null) return null;
  final lower = status.trim().toLowerCase();
  for (final opt in _routineStatusOptions) {
    if (opt.value.toLowerCase() == lower) return opt;
  }
  return null;
}

String _formatRollBadge(String rawRoll) {
  final trimmed = rawRoll.trim();
  if (trimmed.isEmpty) return '#—';
  final numeric = int.tryParse(trimmed);
  if (numeric != null && numeric >= 0 && numeric < 10) {
    return '#0$numeric';
  }
  return '#$trimmed';
}

/// Section selector pills (`Jama'th`, `Haddad & Thasbeeh`, `Qira'th`,
/// `Class Performance`) showing pending/completed counts for the active batch.
class DailySectionSelectorCard extends StatelessWidget {
  final DailyReportSection activeSection;
  final List<StudentModel> students;
  final Map<String, StudentDailyReportModel> dailyByStudent;
  final ValueChanged<DailyReportSection> onSelectSection;
  final bool isMobile;

  const DailySectionSelectorCard({
    super.key,
    required this.activeSection,
    required this.students,
    required this.dailyByStudent,
    required this.onSelectSection,
    required this.isMobile,
  });

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 18,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _emeraldMint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.grid_view_rounded,
                  size: 15,
                  color: _forestGreen,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Select Report Section',
                  style: GoogleFonts.outfit(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              if (students.isNotEmpty)
                Text(
                  '${students.length} students',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: DailyReportSection.values.map((section) {
              final isSelected = section == activeSection;
              final pendingCount = students
                  .where(
                    (s) =>
                        !(dailyByStudent[s.studentId]
                                ?.hasSectionRecorded(section) ??
                            false),
                  )
                  .length;
              final allDone = students.isNotEmpty && pendingCount == 0;

              final Color bgColor;
              final Color borderColor;
              final Color textColor;
              if (isSelected) {
                bgColor = _forestGreen;
                borderColor = _forestGreen;
                textColor = Colors.white;
              } else if (allDone) {
                bgColor = _emeraldMint.withValues(alpha: 0.7);
                borderColor = const Color(0xFF10B981).withValues(alpha: 0.4);
                textColor = const Color(0xFF1B4332);
              } else {
                bgColor = const Color(0xFFF8FAFC);
                borderColor = AppTheme.borderLight;
                textColor = AppTheme.textPrimary;
              }

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    if (!isSelected) {
                      HapticFeedback.selectionClick();
                      onSelectSection(section);
                    }
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: borderColor,
                        width: isSelected ? 1.5 : 1.1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (allDone) ...[
                          Icon(
                            Icons.check_circle_rounded,
                            size: 15,
                            color: isSelected
                                ? const Color(0xFFA7F3D0)
                                : const Color(0xFF10B981),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          section.label,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                        if (students.isNotEmpty && !allDone) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white.withValues(alpha: 0.2)
                                  : _emeraldMint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$pendingCount',
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color:
                                    isSelected ? Colors.white : _forestGreen,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Fast single-screen batch list card for recording Daily Reports across all
/// pending students in the selected Batch.
class DailyReportBatchEntryCard extends StatefulWidget {
  final DailyReportSection activeSection;
  final DateTime selectedDate;
  final String batchLabel;
  final List<StudentModel> students;
  final Map<String, StudentDailyReportModel> dailyByStudent;
  final Map<String, String> routineSelections;
  final DailyClassScoreControllers Function(String studentId)
      controllerForStudent;
  final bool isSaving;
  final bool isMobile;
  final void Function(String studentId, String status) onSelectRoutine;
  final void Function(List<StudentModel> pendingStudents) onMarkAllDone;
  final VoidCallback onClearSelections;
  final Future<void> Function(List<StudentModel> pendingStudents)
      onSaveRoutineBatch;
  final Future<void> Function(List<StudentModel> pendingStudents)
      onSaveClassBatch;
  final ValueChanged<DailyReportSection> onSwitchSection;
  final VoidCallback onScoreChanged;

  const DailyReportBatchEntryCard({
    super.key,
    required this.activeSection,
    required this.selectedDate,
    required this.batchLabel,
    required this.students,
    required this.dailyByStudent,
    required this.routineSelections,
    required this.controllerForStudent,
    required this.isSaving,
    required this.isMobile,
    required this.onSelectRoutine,
    required this.onMarkAllDone,
    required this.onClearSelections,
    required this.onSaveRoutineBatch,
    required this.onSaveClassBatch,
    required this.onSwitchSection,
    required this.onScoreChanged,
  });

  @override
  State<DailyReportBatchEntryCard> createState() =>
      _DailyReportBatchEntryCardState();
}

class _DailyReportBatchEntryCardState extends State<DailyReportBatchEntryCard> {
  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  bool _showRecordedStudents = false;

  @override
  void didUpdateWidget(covariant DailyReportBatchEntryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeSection != widget.activeSection) {
      _showRecordedStudents = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingStudents = widget.students
        .where(
          (s) =>
              !(widget.dailyByStudent[s.studentId]
                      ?.hasSectionRecorded(widget.activeSection) ??
                  false),
        )
        .toList();
    final recordedStudents = widget.students
        .where(
          (s) =>
              widget.dailyByStudent[s.studentId]
                  ?.hasSectionRecorded(widget.activeSection) ??
              false,
        )
        .toList();

    final isRoutine =
        widget.activeSection != DailyReportSection.classPerformance;
    final selectedPendingCount = isRoutine
        ? pendingStudents
            .where((s) => widget.routineSelections.containsKey(s.studentId))
            .length
        : pendingStudents
            .where(
              (s) =>
                  widget.controllerForStudent(s.studentId).isCompleteAndValid,
            )
            .length;
    final allMarkedDone = isRoutine &&
        pendingStudents.isNotEmpty &&
        pendingStudents
            .every((s) => widget.routineSelections[s.studentId] == 'Done');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: _forestGreen.withValues(alpha: 0.06),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Strip
          Padding(
            padding: EdgeInsets.fromLTRB(
              widget.isMobile ? 16 : 20,
              widget.isMobile ? 16 : 20,
              widget.isMobile ? 16 : 20,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.activeSection.label} • Batch List',
                          style: GoogleFonts.outfit(
                            fontSize: widget.isMobile ? 18 : 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          pendingStudents.isEmpty
                              ? '${recordedStudents.length}/${widget.students.length} recorded for ${DateFormat('dd MMM yyyy').format(widget.selectedDate)}'
                              : '${pendingStudents.length} pending${recordedStudents.isNotEmpty ? ' • ${recordedStudents.length} recorded' : ''} • ${widget.batchLabel}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (recordedStudents.isNotEmpty)
                          InkWell(
                            onTap: () => setState(
                              () => _showRecordedStudents =
                                  !_showRecordedStudents,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _showRecordedStudents
                                    ? _emeraldMint
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _showRecordedStudents
                                      ? _forestGreen.withValues(alpha: 0.35)
                                      : AppTheme.borderLight,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 13,
                                    color: _forestGreen,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '✓ ${recordedStudents.length} Recorded',
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: _forestGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (isRoutine && pendingStudents.isNotEmpty)
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: widget.isSaving
                                  ? null
                                  : () {
                                      HapticFeedback.lightImpact();
                                      if (allMarkedDone) {
                                        widget.onClearSelections();
                                      } else {
                                        widget.onMarkAllDone(pendingStudents);
                                      }
                                    },
                              borderRadius: BorderRadius.circular(20),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: allMarkedDone
                                      ? _forestGreen
                                      : _emeraldMint,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: allMarkedDone
                                        ? _forestGreen
                                        : const Color(0xFF1B4332)
                                            .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      allMarkedDone
                                          ? Icons.clear_all_rounded
                                          : Icons.done_all_rounded,
                                      size: 15,
                                      color: allMarkedDone
                                          ? Colors.white
                                          : const Color(0xFF1B4332),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      allMarkedDone
                                          ? 'Clear All'
                                          : 'Mark All Done',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: allMarkedDone
                                            ? Colors.white
                                            : const Color(0xFF1B4332),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(color: AppTheme.dividerLight, height: 1),

          // Main List Body
          if (pendingStudents.isEmpty)
            _buildSectionCompletedBody(context, recordedStudents)
          else ...[
            Padding(
              padding: EdgeInsets.all(widget.isMobile ? 12 : 16),
              child: Column(
                children: [
                  for (var i = 0; i < pendingStudents.length; i++) ...[
                    if (isRoutine)
                      _RoutineStudentRowCard(
                        student: pendingStudents[i],
                        selectedStatus:
                            widget.routineSelections[pendingStudents[i].studentId],
                        isMobile: widget.isMobile,
                        onSelect: (status) => widget.onSelectRoutine(
                          pendingStudents[i].studentId,
                          status,
                        ),
                      )
                    else
                      _ClassPerformanceStudentRowCard(
                        student: pendingStudents[i],
                        controllers: widget.controllerForStudent(
                          pendingStudents[i].studentId,
                        ),
                        isMobile: widget.isMobile,
                        onChanged: widget.onScoreChanged,
                      ),
                    if (i < pendingStudents.length - 1)
                      const SizedBox(height: 10),
                  ],
                  if (_showRecordedStudents && recordedStudents.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildLockedRecordedList(recordedStudents),
                  ],
                ],
              ),
            ),

            // Bottom Prominent Batch Save Action Bar
            Container(
              padding: EdgeInsets.fromLTRB(
                widget.isMobile ? 14 : 20,
                14,
                widget.isMobile ? 14 : 20,
                widget.isMobile ? 16 : 20,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAF7),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
                border: Border(
                  top: BorderSide(color: AppTheme.borderLight),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: widget.isSaving ||
                              (isRoutine && selectedPendingCount == 0)
                          ? null
                          : () {
                              if (isRoutine) {
                                widget.onSaveRoutineBatch(pendingStudents);
                              } else {
                                widget.onSaveClassBatch(pendingStudents);
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _forestGreen,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFE2E8F0),
                        disabledForegroundColor: AppTheme.textMuted,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.isSaving)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            else
                              const Icon(Icons.check_rounded, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Save ${widget.activeSection.label} Report ($selectedPendingCount Selected)',
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionCompletedBody(
    BuildContext context,
    List<StudentModel> recordedStudents,
  ) {
    final otherPendingSections = DailyReportSection.values.where((sec) {
      if (sec == widget.activeSection) return false;
      return widget.students.any(
        (s) =>
            !(widget.dailyByStudent[s.studentId]?.hasSectionRecorded(sec) ??
                false),
      );
    }).toList();

    return Padding(
      padding: EdgeInsets.all(widget.isMobile ? 18 : 24),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: _emeraldMint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.done_all_rounded,
              size: 30,
              color: _forestGreen,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${widget.activeSection.label} Completed',
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'All ${widget.students.length} students already have ${widget.activeSection.label} recorded for ${DateFormat('EEE, dd MMM yyyy').format(widget.selectedDate)}.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppTheme.textSecondary,
              height: 1.4,
            ),
          ),
          if (otherPendingSections.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: otherPendingSections.map((sec) {
                return ActionChip(
                  avatar: const Icon(
                    Icons.arrow_forward_rounded,
                    size: 15,
                    color: _forestGreen,
                  ),
                  label: Text(
                    'Enter ${sec.label}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _forestGreen,
                    ),
                  ),
                  backgroundColor: _emeraldMint,
                  side: BorderSide(
                    color: _forestGreen.withValues(alpha: 0.25),
                  ),
                  onPressed: () => widget.onSwitchSection(sec),
                );
              }).toList(),
            ),
          ],
          if (_showRecordedStudents && recordedStudents.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildLockedRecordedList(recordedStudents),
          ],
        ],
      ),
    );
  }

  Widget _buildLockedRecordedList(List<StudentModel> recordedStudents) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: _forestGreen,
              ),
              const SizedBox(width: 6),
              Text(
                'Already Recorded (${recordedStudents.length})',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _forestGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...recordedStudents.map((student) {
            final existing = widget.dailyByStudent[student.studentId];
            final String valueLabel;
            switch (widget.activeSection) {
              case DailyReportSection.jamath:
                valueLabel = existing?.jamath ?? 'Recorded';
                break;
              case DailyReportSection.haddad:
                valueLabel = existing?.haddadThasbeeh ?? 'Recorded';
                break;
              case DailyReportSection.qirath:
                valueLabel = existing?.qirath ?? 'Recorded';
                break;
              case DailyReportSection.classPerformance:
                final avg = existing?.classAverage;
                valueLabel = avg != null
                    ? 'Avg ${ReportParseUtils.formatScore(avg)}/100'
                    : 'Recorded';
                break;
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Text(
                    _formatRollBadge(student.rollNumber),
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      student.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _emeraldMint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '✓ $valueLabel',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _forestGreen,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _RoutineStudentRowCard extends StatelessWidget {
  final StudentModel student;
  final String? selectedStatus;
  final bool isMobile;
  final ValueChanged<String> onSelect;

  const _RoutineStudentRowCard({
    required this.student,
    required this.selectedStatus,
    required this.isMobile,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final activeMeta = _metaForStatus(selectedStatus);
    final borderColor = activeMeta != null
        ? activeMeta.activeColor.withValues(alpha: 0.45)
        : AppTheme.borderLight;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 16,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color: activeMeta != null
            ? activeMeta.badgeBg.withValues(alpha: 0.16)
            : const Color(0xFFFCFDFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor,
          width: activeMeta != null ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Row: Roll Number Badge + Student Full Name + Status Label Pill
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF1B4332).withValues(alpha: 0.16),
                  ),
                ),
                child: Text(
                  _formatRollBadge(student.rollNumber),
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1B4332),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    if (student.batchName.isNotEmpty)
                      Text(
                        student.batchName,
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
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: activeMeta?.badgeBg ?? const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  activeMeta?.label ?? 'Pending',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: activeMeta?.badgeText ?? AppTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Bottom Row: 4 Animated Circular Status Icon Buttons
          Row(
            children: _routineStatusOptions.map((option) {
              final isSelected = activeMeta?.value == option.value;
              return Expanded(
                child: _AnimatedStatusCircleButton(
                  meta: option,
                  isSelected: isSelected,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onSelect(option.value);
                  },
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _AnimatedStatusCircleButton extends StatelessWidget {
  final _StatusOptionMeta meta;
  final bool isSelected;
  final VoidCallback onTap;

  const _AnimatedStatusCircleButton({
    required this.meta,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedScale(
            scale: isSelected ? 1.1 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? meta.activeColor : Colors.white,
                border: Border.all(
                  color: isSelected
                      ? meta.activeColor
                      : const Color(0xFFCBD5E1),
                  width: isSelected ? 1.8 : 1.2,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: meta.activeColor.withValues(alpha: 0.36),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : const [],
              ),
              alignment: Alignment.center,
              child: Icon(
                meta.icon,
                size: 20,
                color: isSelected ? Colors.white : const Color(0xFF64748B),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            meta.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? meta.badgeText : AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassPerformanceStudentRowCard extends StatelessWidget {
  final StudentModel student;
  final DailyClassScoreControllers controllers;
  final bool isMobile;
  final VoidCallback onChanged;

  const _ClassPerformanceStudentRowCard({
    required this.student,
    required this.controllers,
    required this.isMobile,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final avg = controllers.previewAverage;
    final hasPartial = controllers.hasAnyInput && !controllers.isCompleteAndValid;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 16,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color: avg != null
            ? const Color(0xFFF0FDF4)
            : (hasPartial
                ? const Color(0xFFFFFBEB)
                : const Color(0xFFFCFDFC)),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: avg != null
              ? const Color(0xFF10B981).withValues(alpha: 0.45)
              : (hasPartial
                  ? const Color(0xFFF59E0B).withValues(alpha: 0.5)
                  : AppTheme.borderLight),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF1B4332).withValues(alpha: 0.16),
                  ),
                ),
                child: Text(
                  _formatRollBadge(student.rollNumber),
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1B4332),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  student.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: avg != null
                      ? const Color(0xFFD1FAE5)
                      : (hasPartial
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  avg != null
                      ? 'Avg ${ReportParseUtils.formatScore(avg)}/100'
                      : (hasPartial ? 'Incomplete' : 'Pending'),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: avg != null
                        ? const Color(0xFF1B4332)
                        : (hasPartial
                            ? const Color(0xFFB45309)
                            : AppTheme.textMuted),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _CompactScoreInput(
                  controller: controllers.active,
                  label: 'Active',
                  onChanged: onChanged,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactScoreInput(
                  controller: controllers.discipline,
                  label: 'Discipline',
                  onChanged: onChanged,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactScoreInput(
                  controller: controllers.previousLesson,
                  label: 'Prev Lesson',
                  onChanged: onChanged,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactScoreInput extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  const _CompactScoreInput({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d{0,1})?$')),
      ],
      textAlign: TextAlign.center,
      style: GoogleFonts.outfit(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        color: AppTheme.textPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: '0-100',
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 10,
        ),
        labelStyle: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.textSecondary,
        ),
        hintStyle: GoogleFonts.inter(
          fontSize: 11.5,
          color: AppTheme.textMuted,
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF1D4314), width: 1.6),
        ),
      ),
    );
  }
}
