import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';
import '../models/student_daily_report_model.dart';
import '../models/student_weekly_sulook_model.dart';
import '../services/daily_report_service.dart';

enum _ActivityReportTab { daily, monthly }

/// Shared card displaying a student's **Activity & Sulook Report** across two
/// views matching our Noorani Emerald & Ivory theme:
/// 1. `Daily Report`: Weekly Sulook score card, 3 Daily Spiritual Routine tiles
///    (`Jama'th`, `Haddad & Thasbeeh`, `Qira'th`), Class Performance bars
///    (`Active`, `Discipline`, `Previous Lesson`), and clickable Recent Days.
/// 2. `Monthly Summary (%)`: Interactive month selector, Spiritual Routine
///    Consistency %, Monthly Class Performance Average %, and Monthly Sulook Average.
class StudentActivityReportCard extends StatefulWidget {
  final String studentId;
  final String? studentName;
  final bool compact;

  const StudentActivityReportCard({
    super.key,
    required this.studentId,
    this.studentName,
    this.compact = false,
  });

  @override
  State<StudentActivityReportCard> createState() =>
      _StudentActivityReportCardState();
}

class _StudentActivityReportCardState extends State<StudentActivityReportCard> {
  final DailyReportService _reportService = DailyReportService();

  late Stream<List<StudentDailyReportModel>> _dailyStream;
  late Stream<List<StudentWeeklySulookModel>> _weeklyStream;

  _ActivityReportTab _activeTab = _ActivityReportTab.daily;
  DateTime _selectedDate = _normalizeDate(DateTime.now());
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  static DateTime _normalizeDate(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  /// Resolves the Sunday week-ending date for [date] (Mon-Sun week).
  static DateTime _resolveWeekEnd(DateTime date) {
    final normalized = _normalizeDate(date);
    final diffToSunday = DateTime.sunday - normalized.weekday;
    return normalized.add(Duration(days: diffToSunday));
  }

  static String _formatDateKey(DateTime dt) =>
      DateFormat('yyyy-MM-dd').format(dt);

  static String _formatMonthKey(DateTime dt) =>
      DateFormat('yyyy-MM').format(dt);

  static String _formatShortRange(DateTime weekEnd) {
    final weekStart = weekEnd.subtract(const Duration(days: 6));
    return '${DateFormat('MMM dd').format(weekStart)} – ${DateFormat('MMM dd').format(weekEnd)}';
  }

  @override
  void initState() {
    super.initState();
    _initStreams();
  }

  @override
  void didUpdateWidget(covariant StudentActivityReportCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentId != widget.studentId) {
      _initStreams();
    }
  }

  void _initStreams() {
    _dailyStream =
        _reportService.streamDailyReports(studentId: widget.studentId);
    _weeklyStream =
        _reportService.streamWeeklySulookReports(studentId: widget.studentId);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _forestGreen,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = _normalizeDate(picked);
      _selectedMonth = DateTime(picked.year, picked.month);
    });
  }

  void _stepDate(int delta) {
    final next = _normalizeDate(_selectedDate.add(Duration(days: delta)));
    setState(() {
      _selectedDate = next;
      _selectedMonth = DateTime(next.year, next.month);
    });
  }

  void _stepMonth(int delta) {
    setState(() {
      _selectedMonth =
          DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
    });
  }

  String _conductLabel(double score, {bool monthly = false}) {
    final scope = monthly ? 'Monthly ' : '';
    if (score >= 90) return 'Excellent ${scope}Conduct';
    if (score >= 75) return 'Very Good ${scope}Conduct';
    if (score >= 60) return 'Good ${scope}Conduct';
    return 'Needs Improvement';
  }

  /// Computes consistency percentage (`Done` = 100%, `Partial` = 50%,
  /// `Absent` = 0%, excluding `Medical` and unrecorded `null` days from
  /// the denominator) and count summary.
  ({double? percent, String summary, bool medicalOnly}) _computeRoutineStats(
    List<StudentDailyReportModel> reports,
    String? Function(StudentDailyReportModel r) selector,
  ) {
    int done = 0;
    int partial = 0;
    int absent = 0;
    int medical = 0;
    for (final r in reports) {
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
    final parts = <String>[
      if (done > 0) '$done Done',
      if (partial > 0) '$partial Partial',
      if (absent > 0) '$absent Absent',
      if (medical > 0) '$medical Medical',
    ];
    return (
      percent: pct,
      summary: parts.isNotEmpty ? parts.join(' • ') : 'Not Recorded',
      medicalOnly: counted == 0 && medical > 0,
    );
  }

  double? _averageMetric(
    List<StudentDailyReportModel> reports,
    double? Function(StudentDailyReportModel r) selector,
  ) {
    final values = reports.map(selector).whereType<double>().toList();
    if (values.isEmpty) return null;
    final total = values.fold<double>(0.0, (acc, v) => acc + v);
    return (total / values.length).clamp(0.0, 100.0);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: _forestGreen.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: StreamBuilder<List<StudentDailyReportModel>>(
        stream: _dailyStream,
        builder: (context, dailySnap) {
          return StreamBuilder<List<StudentWeeklySulookModel>>(
            stream: _weeklyStream,
            builder: (context, weeklySnap) {
              final hasError = dailySnap.hasError || weeklySnap.hasError;
              final isLoading =
                  (dailySnap.connectionState == ConnectionState.waiting &&
                          !dailySnap.hasData) ||
                      (weeklySnap.connectionState == ConnectionState.waiting &&
                          !weeklySnap.hasData);

              final dailyReports = dailySnap.data ?? const [];
              final weeklyReports = weeklySnap.data ?? const [];

              return Padding(
                padding: EdgeInsets.all(widget.compact ? 14 : 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildCardHeader(),
                    const SizedBox(height: 12),
                    _buildTabSwitcher(),
                    const SizedBox(height: 14),
                    if (hasError)
                      _buildErrorState()
                    else if (isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: SpinKitFadingCircle(
                            color: _forestGreen,
                            size: 32,
                          ),
                        ),
                      )
                    else
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: _activeTab == _ActivityReportTab.daily
                            ? KeyedSubtree(
                                key: const ValueKey('daily_view'),
                                child: _buildDailyView(
                                  dailyReports: dailyReports,
                                  weeklyReports: weeklyReports,
                                ),
                              )
                            : KeyedSubtree(
                                key: const ValueKey('monthly_view'),
                                child: _buildMonthlyView(
                                  dailyReports: dailyReports,
                                  weeklyReports: weeklyReports,
                                ),
                              ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildCardHeader() {
    final isDaily = _activeTab == _ActivityReportTab.daily;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _emeraldMint,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(
            Icons.assignment_turned_in_rounded,
            size: 19,
            color: _forestGreen,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isDaily
                    ? 'Daily Activity & Sulook Report'
                    : 'Activity & Sulook Report',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: widget.compact ? 15.5 : 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              if (widget.studentName != null &&
                  widget.studentName!.trim().isNotEmpty)
                Text(
                  widget.studentName!.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F6F4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          _buildSegmentItem(
            tab: _ActivityReportTab.daily,
            label: 'Daily Report',
            icon: Icons.today_rounded,
          ),
          const SizedBox(width: 4),
          _buildSegmentItem(
            tab: _ActivityReportTab.monthly,
            label: 'Monthly Summary (%)',
            icon: Icons.check_circle_outline_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentItem({
    required _ActivityReportTab tab,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _activeTab == tab;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (_activeTab == tab) return;
            setState(() => _activeTab = tab);
          },
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
            decoration: BoxDecoration(
              color: isSelected ? _forestGreen : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: isSelected ? Colors.white : AppTheme.textSecondary,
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
                      color: isSelected ? Colors.white : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==================== VIEW 1: DAILY REPORT ====================
  Widget _buildDailyView({
    required List<StudentDailyReportModel> dailyReports,
    required List<StudentWeeklySulookModel> weeklyReports,
  }) {
    final dateKey = _formatDateKey(_selectedDate);
    final weekEnd = _resolveWeekEnd(_selectedDate);
    final weekKey = _formatDateKey(weekEnd);
    final isToday = _selectedDate == _normalizeDate(DateTime.now());
    final dateHeadline = isToday
        ? 'Today (${DateFormat('dd MMM yyyy').format(_selectedDate)})'
        : DateFormat('EEE, dd MMM yyyy').format(_selectedDate);

    StudentDailyReportModel? selectedDaily;
    for (final r in dailyReports) {
      if (r.date == dateKey) {
        selectedDaily = r;
        break;
      }
    }

    StudentWeeklySulookModel? selectedWeekly;
    bool isFallbackLatestSulook = false;
    for (final w in weeklyReports) {
      if (w.weekEndDate == weekKey) {
        selectedWeekly = w;
        break;
      }
    }
    if (selectedWeekly == null && weeklyReports.isNotEmpty) {
      selectedWeekly = weeklyReports.first;
      isFallbackLatestSulook = true;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 0. Interactive Date Selector (< Today / Selected Date > + calendar)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            children: [
              _buildStepArrowButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Previous Day',
                onTap: () => _stepDate(-1),
              ),
              Expanded(
                child: InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: _forestGreen,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            dateHeadline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _buildStepArrowButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Next Day',
                onTap: () => _stepDate(1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 1. Weekly Sulook Card (Selected week or Latest fallback)
        _buildWeeklySulookSection(
          weekEnd: weekEnd,
          weekly: selectedWeekly,
          isLatestFallback: isFallbackLatestSulook,
        ),
        const SizedBox(height: 14),

        // 2. Daily Spiritual Routine
        _buildDailyRoutineSection(selectedDaily),
        const SizedBox(height: 14),

        // 3. Class Performance (Marks out of 100)
        _buildDailyClassPerformanceSection(
          selectedDaily,
          latestReport: dailyReports.isNotEmpty ? dailyReports.first : null,
        ),
        const SizedBox(height: 14),

        // 4. Recent Days Switcher
        _buildRecentDaysStrip(dailyReports, dateKey),
      ],
    );
  }

  Widget _buildWeeklySulookSection({
    required DateTime weekEnd,
    required StudentWeeklySulookModel? weekly,
    bool isLatestFallback = false,
  }) {
    final rangeStr = weekly != null && weekly.weekLabel.isNotEmpty
        ? weekly.weekLabel
        : _formatShortRange(weekEnd);
    final score = weekly?.sulookScore;
    final headingPrefix =
        isLatestFallback ? 'LATEST WEEKLY SULOOK' : 'WEEKLY SULOOK SCORE';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFCFDF9), Color(0xFFF2F8F3)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _forestGreen.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '$headingPrefix ($rangeStr)',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (score != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: _emeraldMint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _conductLabel(score),
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: _forestGreen,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (score != null) ...[
            Row(
              children: [
                Text(
                  '${ReportParseUtils.formatScore(score)} / 100',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _forestGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildScoreBar(
                    fraction: (score / 100.0).clamp(0.0, 1.0),
                    color: _forestGreen,
                    height: 9,
                  ),
                ),
              ],
            ),
            if (weekly!.remarks.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Note: ${weekly.remarks}',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppTheme.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ] else
            Text(
              'No Sulook score recorded for $rangeStr yet.',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDailyRoutineSection(StudentDailyReportModel? report) {
    final formattedDate = DateFormat('dd MMM yyyy').format(_selectedDate);
    final jamath = report?.jamath;
    final haddad = report?.haddadThasbeeh;
    final qirath = report?.qirath;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FBFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DAILY SPIRITUAL ROUTINE ($formattedDate)',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 310;
              final tiles = [
                _buildRoutineTile("Jama'th", jamath),
                _buildRoutineTile('Haddad &\nThasbeeh', haddad),
                _buildRoutineTile("Qira'th", qirath),
              ];
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    tiles[0],
                    const SizedBox(height: 8),
                    tiles[1],
                    const SizedBox(height: 8),
                    tiles[2],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tiles[0]),
                    const SizedBox(width: 8),
                    Expanded(child: tiles[1]),
                    const SizedBox(width: 8),
                    Expanded(child: tiles[2]),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRoutineTile(String title, String? status) {
    final meta = _statusMeta(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox(
            height: 32,
            child: Center(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: meta.bgColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: meta.fgColor.withValues(alpha: 0.2)),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(meta.icon, size: 12, color: meta.fgColor),
                  const SizedBox(width: 3),
                  Text(
                    meta.label,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: meta.fgColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  ({String label, Color bgColor, Color fgColor, IconData icon}) _statusMeta(
    String? raw,
  ) {
    switch (raw?.toLowerCase()) {
      case 'done':
        return (
          label: 'Done',
          bgColor: _emeraldMint,
          fgColor: _forestGreen,
          icon: Icons.check_rounded,
        );
      case 'partial':
        return (
          label: 'Partial',
          bgColor: const Color(0xFFFEF3C7),
          fgColor: const Color(0xFFB45309),
          icon: Icons.contrast_rounded,
        );
      case 'absent':
        return (
          label: 'Absent',
          bgColor: const Color(0xFFFEE2E2),
          fgColor: const Color(0xFFB91C1C),
          icon: Icons.close_rounded,
        );
      case 'medical':
        return (
          label: 'Medical',
          bgColor: const Color(0xFFE0F2FE),
          fgColor: const Color(0xFF0369A1),
          icon: Icons.local_hospital_outlined,
        );
      default:
        return (
          label: 'Not Recorded',
          bgColor: const Color(0xFFF1F5F9),
          fgColor: AppTheme.textMuted,
          icon: Icons.remove_circle_outline_rounded,
        );
    }
  }

  Widget _buildDailyClassPerformanceSection(
    StudentDailyReportModel? report, {
    required StudentDailyReportModel? latestReport,
  }) {
    final classAvg = report?.classAverage;
    final hasClassMarks = report != null && report.hasAnyClassMarks;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FBFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'CLASS PERFORMANCE (Marks out of 100)',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              if (classAvg != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _emeraldMint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Avg ${classAvg.toStringAsFixed(1)}%',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _forestGreen,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (hasClassMarks) ...[
            _buildMetricBarRow(
              label: 'Active',
              valueLabel: report.classActive != null
                  ? '${ReportParseUtils.formatScore(report.classActive!)}/100'
                  : 'Not Recorded',
              fraction: report.classActive != null
                  ? (report.classActive! / 100.0).clamp(0.0, 1.0)
                  : 0.0,
              isUnrecorded: report.classActive == null,
            ),
            const SizedBox(height: 10),
            _buildMetricBarRow(
              label: 'Discipline',
              valueLabel: report.classDiscipline != null
                  ? '${ReportParseUtils.formatScore(report.classDiscipline!)}/100'
                  : 'Not Recorded',
              fraction: report.classDiscipline != null
                  ? (report.classDiscipline! / 100.0).clamp(0.0, 1.0)
                  : 0.0,
              isUnrecorded: report.classDiscipline == null,
            ),
            const SizedBox(height: 10),
            _buildMetricBarRow(
              label: 'Previous Lesson',
              valueLabel: report.classPreviousLesson != null
                  ? '${ReportParseUtils.formatScore(report.classPreviousLesson!)}/100'
                  : 'Not Recorded',
              fraction: report.classPreviousLesson != null
                  ? (report.classPreviousLesson! / 100.0).clamp(0.0, 1.0)
                  : 0.0,
              isUnrecorded: report.classPreviousLesson == null,
            ),
          ] else if (report != null) ...[
            Text(
              'Class Performance: Not Recorded for ${DateFormat('dd MMM yyyy').format(_selectedDate)} yet.',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppTheme.textMuted,
              ),
            ),
          ] else ...[
            Text(
              'No daily activity report logged for ${DateFormat('dd MMM yyyy').format(_selectedDate)}.',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppTheme.textMuted,
              ),
            ),
            if (latestReport != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  final parsed = DateTime.tryParse(latestReport.date);
                  if (parsed == null) return;
                  setState(() {
                    _selectedDate = _normalizeDate(parsed);
                    _selectedMonth = DateTime(parsed.year, parsed.month);
                  });
                },
                icon: const Icon(Icons.history_rounded, size: 15),
                label: Text(
                  'View Latest (${_formatRecentChipDate(latestReport.date)})',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _forestGreen,
                  side: BorderSide(color: _forestGreen.withValues(alpha: 0.35)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ],
          if (report != null && report.remarks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Text(
                'Remarks: ${report.remarks}',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatRecentChipDate(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return dateStr;
    return DateFormat('dd MMM').format(parsed);
  }

  Widget _buildRecentDaysStrip(
    List<StudentDailyReportModel> dailyReports,
    String activeDateKey,
  ) {
    if (dailyReports.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Text(
          'Recent Days: No daily reports logged yet.',
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppTheme.textMuted,
          ),
        ),
      );
    }

    final recent = dailyReports.take(12).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recent Days',
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: recent.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final item = recent[index];
              final isSelected = item.date == activeDateKey;
              final parsed = DateTime.tryParse(item.date);
              final label =
                  parsed != null ? DateFormat('dd MMM').format(parsed) : item.date;

              return Material(
                color: isSelected ? _forestGreen : const Color(0xFFF3F6F4),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  onTap: () {
                    if (parsed == null) return;
                    setState(() {
                      _selectedDate = _normalizeDate(parsed);
                      _selectedMonth = DateTime(parsed.year, parsed.month);
                    });
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected ? _forestGreen : AppTheme.borderLight,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? Colors.white : AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: isSelected ? Colors.white : _forestGreen,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ==================== VIEW 2: MONTHLY SUMMARY (%) ====================
  Widget _buildMonthlyView({
    required List<StudentDailyReportModel> dailyReports,
    required List<StudentWeeklySulookModel> weeklyReports,
  }) {
    final monthKey = _formatMonthKey(_selectedMonth);
    final monthLabel = DateFormat('MMMM yyyy').format(_selectedMonth);

    final monthDaily =
        dailyReports.where((r) => r.date.startsWith(monthKey)).toList();
    final monthWeekly = weeklyReports
        .where((w) => w.weekEndDate.startsWith(monthKey))
        .toList();

    final daysCount = monthDaily.length;
    final jamathStats =
        _computeRoutineStats(monthDaily, (r) => r.jamath);
    final haddadStats =
        _computeRoutineStats(monthDaily, (r) => r.haddadThasbeeh);
    final qirathStats =
        _computeRoutineStats(monthDaily, (r) => r.qirath);

    final activeAvg = _averageMetric(monthDaily, (r) => r.classActive);
    final disciplineAvg =
        _averageMetric(monthDaily, (r) => r.classDiscipline);
    final prevLessonAvg =
        _averageMetric(monthDaily, (r) => r.classPreviousLesson);

    final double? sulookAvg = monthWeekly.isEmpty
        ? null
        : (monthWeekly.fold<double>(0.0, (sum, w) => sum + w.sulookScore) /
                monthWeekly.length)
            .clamp(0.0, 100.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Month Switcher Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            children: [
              _buildStepArrowButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Previous Month',
                onTap: () => _stepMonth(-1),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      monthLabel,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '($daysCount ${daysCount == 1 ? 'Day' : 'Days'} Logged)',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: daysCount > 0 ? _forestGreen : AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStepArrowButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Next Month',
                onTap: () => _stepMonth(1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (monthDaily.isEmpty && monthWeekly.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FBFA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.calendar_month_outlined,
                  size: 36,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 8),
                Text(
                  'No reports logged for this month yet',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'No entries found in $monthLabel. Use the arrows above to browse other months.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          )
        else ...[
          // 1. Spiritual Routine Consistency (%)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FBFA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SPIRITUAL ROUTINE CONSISTENCY (%)',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                _buildMetricBarRow(
                  label: "Jama'th",
                  valueLabel: jamathStats.percent != null
                      ? '${jamathStats.percent!.toStringAsFixed(0)}%'
                      : (jamathStats.medicalOnly ? 'Excused' : 'Not Recorded'),
                  fraction: jamathStats.percent != null
                      ? (jamathStats.percent! / 100.0)
                      : 0.0,
                  countSummary: jamathStats.summary,
                  isUnrecorded:
                      jamathStats.percent == null && !jamathStats.medicalOnly,
                ),
                const SizedBox(height: 12),
                _buildMetricBarRow(
                  label: 'Haddad & Thasbeeh',
                  valueLabel: haddadStats.percent != null
                      ? '${haddadStats.percent!.toStringAsFixed(0)}%'
                      : (haddadStats.medicalOnly ? 'Excused' : 'Not Recorded'),
                  fraction: haddadStats.percent != null
                      ? (haddadStats.percent! / 100.0)
                      : 0.0,
                  countSummary: haddadStats.summary,
                  isUnrecorded:
                      haddadStats.percent == null && !haddadStats.medicalOnly,
                ),
                const SizedBox(height: 12),
                _buildMetricBarRow(
                  label: "Qira'th",
                  valueLabel: qirathStats.percent != null
                      ? '${qirathStats.percent!.toStringAsFixed(0)}%'
                      : (qirathStats.medicalOnly ? 'Excused' : 'Not Recorded'),
                  fraction: qirathStats.percent != null
                      ? (qirathStats.percent! / 100.0)
                      : 0.0,
                  countSummary: qirathStats.summary,
                  isUnrecorded:
                      qirathStats.percent == null && !qirathStats.medicalOnly,
                ),
                const SizedBox(height: 10),
                Text(
                  'Scoring: Done 100% • Partial 50% • Absent 0% • Medical Excused',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Monthly Class Performance Average (%)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FBFA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MONTHLY CLASS PERFORMANCE AVERAGE (%)',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                _buildMetricBarRow(
                  label: 'Active',
                  valueLabel: activeAvg != null
                      ? '${activeAvg.toStringAsFixed(1)}%'
                      : 'Not Recorded',
                  fraction: activeAvg != null ? (activeAvg / 100.0) : 0.0,
                  isUnrecorded: activeAvg == null,
                ),
                const SizedBox(height: 10),
                _buildMetricBarRow(
                  label: 'Discipline',
                  valueLabel: disciplineAvg != null
                      ? '${disciplineAvg.toStringAsFixed(1)}%'
                      : 'Not Recorded',
                  fraction:
                      disciplineAvg != null ? (disciplineAvg / 100.0) : 0.0,
                  isUnrecorded: disciplineAvg == null,
                ),
                const SizedBox(height: 10),
                _buildMetricBarRow(
                  label: 'Previous Lesson',
                  valueLabel: prevLessonAvg != null
                      ? '${prevLessonAvg.toStringAsFixed(1)}%'
                      : 'Not Recorded',
                  fraction:
                      prevLessonAvg != null ? (prevLessonAvg / 100.0) : 0.0,
                  isUnrecorded: prevLessonAvg == null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Monthly Sulook Average Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFCFDF9), Color(0xFFF2F8F3)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _forestGreen.withValues(alpha: 0.16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                          color: Color(0xFFD97706),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'MONTHLY SULOOK AVERAGE',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    if (sulookAvg != null)
                      Text(
                        '${sulookAvg.toStringAsFixed(1)}% (${monthWeekly.length} ${monthWeekly.length == 1 ? 'Week' : 'Weeks'})',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: _forestGreen,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (sulookAvg != null)
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: 170,
                        child: _buildScoreBar(
                          fraction: (sulookAvg / 100.0).clamp(0.0, 1.0),
                          color: _forestGreen,
                          height: 9,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _emeraldMint,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _conductLabel(sulookAvg, monthly: true),
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _forestGreen,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Text(
                    'No weekly Sulook evaluations logged in $monthLabel yet.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStepArrowButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        backgroundColor: _emeraldMint,
        foregroundColor: _forestGreen,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon, size: 20),
    );
  }

  Widget _buildMetricBarRow({
    required String label,
    required String valueLabel,
    required double fraction,
    String? countSummary,
    bool isUnrecorded = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTiny = constraints.maxWidth < 310;
        final barColor = isUnrecorded
            ? AppTheme.textMuted
            : (fraction >= 0.85
                ? _forestGreen
                : (fraction >= 0.65
                    ? const Color(0xFF15803D)
                    : (fraction >= 0.45
                        ? const Color(0xFFD97706)
                        : const Color(0xFFDC2626))));

        final Widget metricRow;
        if (isTiny) {
          metricRow = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    valueLabel,
                    style: GoogleFonts.inter(
                      fontSize: isUnrecorded ? 11.5 : 12.5,
                      fontWeight: FontWeight.w700,
                      color: isUnrecorded ? AppTheme.textMuted : _forestGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              _buildScoreBar(fraction: fraction, color: barColor),
            ],
          );
        } else {
          metricRow = Row(
            children: [
              Expanded(
                flex: 4,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: isUnrecorded || valueLabel.length > 6 ? 86 : 58,
                child: Text(
                  valueLabel,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.inter(
                    fontSize: isUnrecorded ? 11.5 : 12.5,
                    fontWeight: FontWeight.w700,
                    color: isUnrecorded ? AppTheme.textMuted : AppTheme.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: _buildScoreBar(fraction: fraction, color: barColor),
              ),
            ],
          );
        }

        if (countSummary == null || countSummary.isEmpty) {
          return metricRow;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            metricRow,
            const SizedBox(height: 3),
            Text(
              countSummary,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildScoreBar({
    required double fraction,
    required Color color,
    double height = 8,
  }) {
    final safeFraction = fraction.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: safeFraction,
        minHeight: height,
        backgroundColor: const Color(0xFFE5ECE7),
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.danger.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppTheme.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Unable to load Activity & Sulook reports right now.',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppTheme.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
