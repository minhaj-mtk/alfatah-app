import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'admin_shell_screen.dart';
import '../../providers/academic_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../models/batch_model.dart';
import '../../models/attendance_model.dart';
import '../../models/student_model.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/student_avatar.dart';
import '../../widgets/attendance_record_actions.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';

class AdminAttendanceScreen extends StatefulWidget {
  final bool embedded;
  const AdminAttendanceScreen({Key? key, this.embedded = false}) : super(key: key);

  @override
  State<AdminAttendanceScreen> createState() => _AdminAttendanceScreenState();
}

class _AdminAttendanceScreenState extends State<AdminAttendanceScreen> {
  BatchModel? _selectedBatch;
  String? _selectedStatusFilter;
  String _searchQuery = '';
  String _selectedDateFilter = 'All Time';
  DateTimeRange? _customDateRange;

  DateTimeRange? _getDateRangeForFilter() {
    final now = DateTime.now();
    switch (_selectedDateFilter) {
      case 'Today':
        final start = DateTime(now.year, now.month, now.day, 0, 0, 0);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'This Week':
        final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
        final start = DateTime(monday.year, monday.month, monday.day, 0, 0, 0);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'This Month':
        final start = DateTime(now.year, now.month, 1, 0, 0, 0);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'Custom Range':
        if (_customDateRange != null) {
          final start = DateTime(
            _customDateRange!.start.year,
            _customDateRange!.start.month,
            _customDateRange!.start.day,
            0,
            0,
            0,
          );
          final end = DateTime(
            _customDateRange!.end.year,
            _customDateRange!.end.month,
            _customDateRange!.end.day,
            23,
            59,
            59,
            999,
          );
          return DateTimeRange(start: start, end: end);
        }
        return null;
      case 'All Time':
      default:
        return null;
    }
  }

  bool _matchesDateFilter(AttendanceModel record, DateTimeRange? range) {
    if (range == null) return true;

    DateTime? recordDate;
    if (record.date.isNotEmpty) {
      recordDate = DateTime.tryParse(record.date);
    }
    recordDate ??= record.markedAt;

    final checkDate = DateTime(recordDate.year, recordDate.month, recordDate.day);
    final startDate = DateTime(range.start.year, range.start.month, range.start.day);
    final endDate = DateTime(range.end.year, range.end.month, range.end.day);

    return (checkDate.isAtSameMomentAs(startDate) || checkDate.isAfter(startDate)) &&
        (checkDate.isAtSameMomentAs(endDate) || checkDate.isBefore(endDate));
  }

  Future<void> _onDateFilterChanged(String? val) async {
    if (val == null) return;
    if (val == 'Custom Range') {
      final now = DateTime.now();
      final initial = _customDateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          );
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035),
        initialDateRange: initial,
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: AppTheme.primary,
                onPrimary: Colors.white,
                onSurface: AppTheme.textPrimary,
              ),
            ),
            child: child!,
          );
        },
      );
      if (picked != null) {
        setState(() {
          _selectedDateFilter = 'Custom Range';
          _customDateRange = picked;
        });
      }
    } else {
      setState(() {
        _selectedDateFilter = val;
      });
    }
  }

  String _formatShortDate(DateTime date) {
    return DateFormat('MMM d').format(date);
  }

  Widget _buildDateFilterDropdown({required bool isMobile}) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.calendar_today_rounded, size: 16, color: AppTheme.primary),
          const SizedBox(width: 8),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedDateFilter,
              dropdownColor: Colors.white,
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textSecondary, size: 18),
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
              items: [
                const DropdownMenuItem(value: 'All Time', child: Text('All Time')),
                const DropdownMenuItem(value: 'Today', child: Text('Today')),
                const DropdownMenuItem(value: 'This Week', child: Text('This Week')),
                const DropdownMenuItem(value: 'This Month', child: Text('This Month')),
                DropdownMenuItem(
                  value: 'Custom Range',
                  child: Text(
                    _customDateRange != null && _selectedDateFilter == 'Custom Range'
                        ? 'Custom: ${_formatShortDate(_customDateRange!.start)} - ${_formatShortDate(_customDateRange!.end)}'
                        : 'Custom Date / Range',
                  ),
                ),
              ],
              onChanged: _onDateFilterChanged,
            ),
          ),
          if (_selectedDateFilter == 'Custom Range' && _customDateRange != null) ...[
            const SizedBox(width: 4),
            InkWell(
              onTap: () => _onDateFilterChanged('Custom Range'),
              borderRadius: BorderRadius.circular(6),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.edit_calendar_rounded, size: 16, color: AppTheme.primary),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);
    final attendanceProv = Provider.of<AttendanceProvider>(context);

    final isMobile = MediaQuery.of(context).size.width < 650;
    final dateRange = _getDateRangeForFilter();

    final content = SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header / Breadcrumb & Date Filter Dropdown
            if (isMobile) ...[
              Row(
                children: [
                  if (_selectedBatch != null) ...[
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary),
                      onPressed: () => setState(() => _selectedBatch = null),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      _selectedBatch == null
                          ? 'Select Batch to View Attendance'
                          : 'Attendance Records: ${_selectedBatch!.batchName} (${_selectedBatch!.batchNumber})',
                      style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: _buildDateFilterDropdown(isMobile: true),
              ),
            ] else ...[
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_selectedBatch != null) ...[
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary),
                          onPressed: () => setState(() => _selectedBatch = null),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        _selectedBatch == null
                            ? 'Select Batch to View Attendance'
                            : 'Attendance: ${_selectedBatch!.batchName} (${_selectedBatch!.batchNumber})',
                        style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildDateFilterDropdown(isMobile: false),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: () => Navigator.pushNamed(context, AppRoutes.adminReports),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 16, color: Color(0xFFF59E0B)),
                        label: Text(
                          'Monthly Register PDF',
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1D4314),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: Color(0xFFD4AF37), width: 1),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),

            // Step 1: Batch Selection Grid (When no batch selected)
            if (_selectedBatch == null) ...[
              if (academic.batches.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Text('No batches found.', style: GoogleFonts.inter(color: AppTheme.textMuted)),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, gridConstraints) {
                    final gridWidth = gridConstraints.maxWidth;
                    final int crossAxisCount = gridWidth < 520 ? 1 : (gridWidth < 900 ? 2 : 3);
                    final double aspect = gridWidth < 520 ? 1.9 : (isMobile ? 1.35 : 1.45);

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: aspect,
                      ),
                      itemCount: academic.batches.length,
                      itemBuilder: (context, index) {
                        final batch = academic.batches[index];
                        final batchRecords = attendanceProv.allAttendance.where((a) {
                          return a.batchId == batch.batchId && _matchesDateFilter(a, dateRange);
                        }).toList();
                        final totalLogs = batchRecords.length;
                        final presentCount = batchRecords.where((r) => r.isPresent).length;
                        final percentageStr = totalLogs > 0
                            ? '${(presentCount / totalLogs * 100).toStringAsFixed(1)}% Present'
                            : '0.0% Present';

                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: AppTheme.borderLight),
                          ),
                          child: InkWell(
                            onTap: () => setState(() => _selectedBatch = batch),
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: EdgeInsets.all(isMobile ? 16 : 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primaryTint,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                                          ),
                                          child: Text(
                                            batch.batchNumber,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.primary, fontSize: 12),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          percentageStr,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: totalLogs > 0 ? AppTheme.success : AppTheme.textMuted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  Text(
                                    batch.batchName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                  ),
                                  Text(
                                    'Course: ${batch.courseName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                  ),
                                  const Spacer(),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '$totalLogs Attendance Logs',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textMuted),
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right_rounded, color: AppTheme.primary),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
            ]
            // Step 2: Batch Attendance Detail & Filter View
            else ...[
              Builder(
                builder: (context) {
                  final batchAttendance = attendanceProv.allAttendance.where((a) {
                    return a.batchId == _selectedBatch!.batchId && _matchesDateFilter(a, dateRange);
                  }).toList();
                  final filtered = batchAttendance.where((a) {
                    final matchesQuery = a.studentName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                        a.rollNumber.toLowerCase().contains(_searchQuery.toLowerCase());
                    final matchesStatus = _selectedStatusFilter == null ||
                        a.status.trim().toLowerCase() == _selectedStatusFilter;
                    return matchesQuery && matchesStatus;
                  }).toList()
                    ..sort((a, b) {
                      final dateCmp = b.date.compareTo(a.date);
                      if (dateCmp != 0) return dateCmp;
                      return StudentModel.compareRollStrings(
                        a.rollNumber,
                        a.studentName,
                        b.rollNumber,
                        b.studentName,
                      );
                    });

                  final stats = attendanceProv.calculateAttendanceStats(batchAttendance);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Responsive Summary Stats Bar
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth > 900 ? 4 : (constraints.maxWidth > 550 ? 2 : 1);
                          final ratio = constraints.maxWidth < 550 ? 2.8 : 2.2;
                          return GridView.count(
                            crossAxisCount: cols,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: ratio,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              StatCard(title: 'Total Logs', value: '${stats['total']}', icon: Icons.fact_check_outlined, iconColor: AppTheme.primary),
                              StatCard(title: 'Present Count', value: '${stats['present']}', icon: Icons.check_circle_outline, iconColor: AppTheme.success),
                              StatCard(title: 'Absent Count', value: '${stats['absent']}', icon: Icons.cancel_outlined, iconColor: AppTheme.danger),
                              StatCard(title: 'Attendance Rate', value: '${stats['percentage']}%', icon: Icons.pie_chart_outline, iconColor: AppTheme.warning),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Filters Bar (stacked on mobile)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final isNarrow = constraints.maxWidth < 650;
                          final searchWidget = TextField(
                            style: GoogleFonts.inter(color: AppTheme.textPrimary),
                            decoration: const InputDecoration(
                              hintText: 'Search by student name or roll number...',
                              prefixIcon: Icon(Icons.search, color: AppTheme.primary),
                              fillColor: Colors.white,
                            ),
                            onChanged: (val) => setState(() => _searchQuery = val),
                          );

                          final filterWidget = Container(
                            height: 52,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String?>(
                                value: _selectedStatusFilter,
                                isExpanded: isNarrow,
                                hint: Text('All Statuses', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
                                dropdownColor: Colors.white,
                                items: const [
                                  DropdownMenuItem(value: null, child: Text('All Statuses', style: TextStyle(color: AppTheme.textPrimary))),
                                  DropdownMenuItem(value: 'present', child: Text('Present Only', style: TextStyle(color: AppTheme.success))),
                                  DropdownMenuItem(value: 'absent', child: Text('Absent Only', style: TextStyle(color: AppTheme.danger))),
                                  DropdownMenuItem(value: 'late', child: Text('Late Only', style: TextStyle(color: Color(0xFF92400E)))),
                                  DropdownMenuItem(value: 'medical', child: Text('Medical Only', style: TextStyle(color: Color(0xFF0369A1)))),
                                ],
                                onChanged: (val) => setState(() => _selectedStatusFilter = val),
                              ),
                            ),
                          );

                          if (isNarrow) {
                            return Column(
                              children: [
                                searchWidget,
                                const SizedBox(height: 10),
                                SizedBox(width: double.infinity, child: filterWidget),
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(child: searchWidget),
                              const SizedBox(width: 16),
                              filterWidget,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Attendance Logs Header + Bulk Delete Action
                      Builder(
                        builder: (context) {
                          final hasNarrowFilter =
                              _selectedStatusFilter != null ||
                              _selectedDateFilter != 'All Time' ||
                              _searchQuery.trim().isNotEmpty;
                          final count = filtered.length;
                          final countLabel =
                              count == 1 ? '1 Record' : '$count Records';
                          final summaryParts = <String>[
                            _selectedBatch!.batchName.isNotEmpty
                                ? _selectedBatch!.batchName
                                : _selectedBatch!.batchNumber,
                            if (_selectedDateFilter != 'All Time')
                              _selectedDateFilter,
                            if (_selectedStatusFilter != null)
                              _selectedStatusFilter!.toUpperCase(),
                            if (_searchQuery.trim().isNotEmpty)
                              'Search: "${_searchQuery.trim()}"',
                          ];

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryTint,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: AppTheme.primary.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Text(
                                    'Attendance Logs ($countLabel)',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                                AttendanceRecordActions.buildBulkDeleteButton(
                                  count: count,
                                  isFiltered: hasNarrowFilter,
                                  onPressed: filtered.isEmpty
                                      ? null
                                      : () => AttendanceRecordActions
                                          .confirmAndBulkDelete(
                                        context,
                                        filtered,
                                        filterSummary:
                                            summaryParts.join(' • '),
                                      ),
                                ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                      // Detailed Table or Mobile Card List
                      Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: AppTheme.borderLight),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: filtered.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(32.0),
                                    child: Text(
                                      _selectedDateFilter == 'All Time'
                                          ? 'No attendance records found.'
                                          : 'No attendance records found for $_selectedDateFilter.',
                                      style: GoogleFonts.inter(color: AppTheme.textMuted),
                                    ),
                                  ),
                                )
                              : LayoutBuilder(
                                  builder: (context, constraints) {
                                    final isMobile = constraints.maxWidth < 650;

                                    if (isMobile) {
                                      return ListView.separated(
                                        shrinkWrap: true,
                                        physics: const NeverScrollableScrollPhysics(),
                                        itemCount: filtered.length,
                                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                                        itemBuilder: (context, index) {
                                          final rec = filtered[index];
                                          final matchedStudent = academic.students
                                              .where((s) => s.studentId == rec.studentId || (s.batchId == rec.batchId && s.rollNumber == rec.rollNumber))
                                              .firstOrNull;
                                          return Container(
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF8FAFC),
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(color: AppTheme.borderLight),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    StudentAvatar(
                                                      photoUrl: matchedStudent?.photoUrl,
                                                      name: rec.studentName,
                                                      radius: 18,
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Expanded(
                                                      child: Text(
                                                        rec.studentName,
                                                        style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.textPrimary),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    AttendanceRecordActions.buildStatusBadge(rec.status),
                                                  ],
                                                ),
                                                const SizedBox(height: 6),
                                                Wrap(
                                                  spacing: 12,
                                                  runSpacing: 4,
                                                  children: [
                                                    Text('Roll: ${rec.rollNumber}', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.bold)),
                                                    Text('Date: ${rec.date}', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
                                                    Text('Time: ${rec.startTime} - ${rec.endTime}', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
                                                  ],
                                                ),
                                                if (rec.remarks.isNotEmpty) ...[
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    'Remarks: ${rec.remarks}',
                                                    style: GoogleFonts.inter(
                                                      fontSize: 11.5,
                                                      fontStyle: FontStyle.italic,
                                                      color: AppTheme.textSecondary,
                                                    ),
                                                  ),
                                                ],
                                                const SizedBox(height: 6),
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.end,
                                                  children: [
                                                    IconButton(
                                                      icon: const Icon(Icons.edit_outlined, size: 19, color: AppTheme.primary),
                                                      tooltip: 'Edit Attendance',
                                                      visualDensity: VisualDensity.compact,
                                                      onPressed: () => AttendanceRecordActions.showEditDialog(context, rec),
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppTheme.danger),
                                                      tooltip: 'Delete Attendance',
                                                      visualDensity: VisualDensity.compact,
                                                      onPressed: () => AttendanceRecordActions.confirmAndDelete(context, rec),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      );
                                    }

                                    return SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: DataTable(
                                        headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                                        columns: [
                                          DataColumn(label: Text('Date', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                          DataColumn(label: Text('Class ID', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                          DataColumn(label: Text('Student Name', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                          DataColumn(label: Text('Roll No', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                          DataColumn(label: Text('Status', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                          DataColumn(label: Text('Time Slot', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                          DataColumn(label: Text('Actions', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                        ],
                                        rows: filtered.map((rec) {
                                          final matchedStudent = academic.students
                                              .where((s) => s.studentId == rec.studentId || (s.batchId == rec.batchId && s.rollNumber == rec.rollNumber))
                                              .firstOrNull;
                                          return DataRow(
                                            cells: [
                                              DataCell(Text(rec.date, style: GoogleFonts.inter(color: AppTheme.textPrimary))),
                                              DataCell(Text(rec.classId, style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 12))),
                                              DataCell(
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    StudentAvatar(
                                                      photoUrl: matchedStudent?.photoUrl,
                                                      name: rec.studentName,
                                                      radius: 14,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Column(
                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(rec.studentName, style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                                                        if (rec.remarks.isNotEmpty)
                                                          Text(
                                                            rec.remarks,
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: GoogleFonts.inter(fontSize: 10.5, color: AppTheme.textMuted),
                                                          ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              DataCell(Text(rec.rollNumber, style: GoogleFonts.inter(color: AppTheme.primary, fontWeight: FontWeight.bold))),
                                              DataCell(AttendanceRecordActions.buildStatusBadge(rec.status)),
                                              DataCell(Text('${rec.startTime} - ${rec.endTime}', style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 12))),
                                              DataCell(
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    IconButton(
                                                      icon: const Icon(Icons.edit_outlined, size: 18, color: AppTheme.primary),
                                                      tooltip: 'Edit Attendance',
                                                      visualDensity: VisualDensity.compact,
                                                      onPressed: () => AttendanceRecordActions.showEditDialog(context, rec),
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppTheme.danger),
                                                      tooltip: 'Delete Attendance',
                                                      visualDensity: VisualDensity.compact,
                                                      onPressed: () => AttendanceRecordActions.confirmAndDelete(context, rec),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          );
                                        }).toList(),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      );

    if (widget.embedded) return content;

    return AdminShellScreen(
      title: 'Attendance Inspector',
      activeRoute: AppRoutes.adminAttendance,
      child: content,
    );
  }
}
