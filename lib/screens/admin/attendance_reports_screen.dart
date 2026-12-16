import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'admin_shell_screen.dart';
import '../../providers/academic_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../models/batch_model.dart';
import '../../models/student_model.dart';
import '../../models/attendance_model.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/student_avatar.dart';
import '../../widgets/attendance_record_actions.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../services/attendance_pdf_service.dart';

class AttendanceReportsScreen extends StatefulWidget {
  const AttendanceReportsScreen({Key? key}) : super(key: key);

  @override
  State<AttendanceReportsScreen> createState() => _AttendanceReportsScreenState();
}

class _AttendanceReportsScreenState extends State<AttendanceReportsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Filters State
  int _selectedYear = 2026;
  int _selectedMonth = 10; // October
  String _selectedAcademicYear = '2025-2026';
  BatchModel? _selectedBatch;
  String _searchQuery = '';
  bool _isExporting = false;

  final List<String> _academicYears = const [
    '2024-2025',
    '2025-2026',
    '2026-2027',
    '2027-2028',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _previousMonth() {
    setState(() {
      if (_selectedMonth == 1) {
        _selectedMonth = 12;
        _selectedYear--;
      } else {
        _selectedMonth--;
      }
    });
  }

  void _nextMonth() {
    setState(() {
      if (_selectedMonth == 12) {
        _selectedMonth = 1;
        _selectedYear++;
      } else {
        _selectedMonth++;
      }
    });
  }

  void _showMonthYearDialog() {
    int tempYear = _selectedYear;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              titlePadding: const EdgeInsets.fromLTRB(20, 18, 14, 12),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryTint,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.calendar_month_rounded, color: AppTheme.forestGreen, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Select Month & Year',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20, color: AppTheme.textSecondary),
                    onPressed: () => Navigator.pop(dialogContext),
                  ),
                ],
              ),
              content: SizedBox(
                width: (MediaQuery.of(context).size.width - 64).clamp(240.0, 380.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Year Navigator
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.chevron_left_rounded, color: AppTheme.textPrimary),
                              onPressed: () {
                                setDialogState(() => tempYear--);
                              },
                            ),
                            Text(
                              '$tempYear',
                              style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                            ),
                            IconButton(
                              icon: const Icon(Icons.chevron_right_rounded, color: AppTheme.textPrimary),
                              onPressed: () {
                                setDialogState(() => tempYear++);
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Months Grid
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 2.2,
                        ),
                        itemCount: 12,
                        itemBuilder: (context, idx) {
                          final monthNum = idx + 1;
                          final isSelected = (_selectedMonth == monthNum) && (_selectedYear == tempYear);
                          final monthStr = DateFormat('MMM').format(DateTime(2026, monthNum));

                          return InkWell(
                            onTap: () {
                              setState(() {
                                _selectedMonth = monthNum;
                                _selectedYear = tempYear;
                              });
                              Navigator.pop(dialogContext);
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              decoration: BoxDecoration(
                                color: isSelected ? AppTheme.forestGreen : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected ? AppTheme.forestGreen : AppTheme.borderLight,
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                monthStr,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                  color: isSelected ? Colors.white : AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<StudentModel> _resolveBatchStudents(
    List<StudentModel> allStudents,
    BatchModel? selectedBatch,
    List<AttendanceModel> monthRecords,
  ) {
    final List<StudentModel> result = [];
    final selectedBatchId = selectedBatch?.batchId ?? '';
    final selectedBatchName = selectedBatch?.batchName.trim().toLowerCase() ?? '';
    final selectedBatchNum = selectedBatch?.batchNumber.trim().toLowerCase() ?? '';

    for (final st in allStudents) {
      if (selectedBatch == null) {
        result.add(st);
      } else {
        final bId = st.batchId.trim();
        final bName = st.batchName.trim().toLowerCase();
        if (bId == selectedBatchId ||
            (selectedBatchName.isNotEmpty && bName == selectedBatchName) ||
            (selectedBatchNum.isNotEmpty && bName == selectedBatchNum)) {
          result.add(st);
        }
      }
    }

    // Merge any student records found in attendance logs
    final existingIds = result.map((s) => s.studentId).toSet();
    for (final rec in monthRecords) {
      if (rec.studentId.isNotEmpty && !existingIds.contains(rec.studentId)) {
        existingIds.add(rec.studentId);
        result.add(
          StudentModel(
            studentId: rec.studentId,
            name: rec.studentName.isNotEmpty ? rec.studentName : 'Student ${rec.rollNumber}',
            rollNumber: rec.rollNumber,
            batchId: rec.batchId.isNotEmpty ? rec.batchId : selectedBatchId,
            batchName: selectedBatch?.batchName ?? rec.batchNumber,
            createdAt: DateTime.now(),
          ),
        );
      }
    }

    // Sort strictly by numeric Roll Number ascending (1, 2, ..., 10), then Name
    result.sort(StudentModel.compareByRollNumber);

    return result;
  }

  Future<void> _exportPdf(List<StudentModel> students, List<AttendanceModel> records) async {
    if (students.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No students enrolled in ${_selectedBatch?.batchName ?? "the selected batch"}.',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isExporting = true);

    try {
      final monthName = DateFormat('MMMM yyyy').format(DateTime(_selectedYear, _selectedMonth));
      final batchName = _selectedBatch?.batchName ?? (_selectedBatch?.batchNumber.isNotEmpty == true ? 'Batch ${_selectedBatch!.batchNumber}' : 'All Batches');

      await AttendancePdfService.printOrExportMonthlyMatrixPdf(
        institutionName: 'MASJID AL FATAH INTEGRATED DARS',
        institutionLocation: 'Pulamanthole, Malappuram',
        monthYearString: monthName,
        year: _selectedYear,
        month: _selectedMonth,
        academicYear: _selectedAcademicYear,
        batchName: batchName,
        students: students,
        attendanceRecords: records,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to generate PDF: $e', style: GoogleFonts.inter()),
            backgroundColor: AppTheme.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);
    final attendanceProv = Provider.of<AttendanceProvider>(context);

    // Auto-select first batch if not set
    if (_selectedBatch == null && academic.batches.isNotEmpty) {
      _selectedBatch = academic.batches.first;
    } else if (_selectedBatch != null &&
        academic.batches.isNotEmpty &&
        !academic.batches.any((b) => b.batchId == _selectedBatch!.batchId)) {
      _selectedBatch = academic.batches.first;
    }

    final isMobile = MediaQuery.of(context).size.width < 800;
    final isTablet = MediaQuery.of(context).size.width < 1100;

    final String monthPrefix = '$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}-';
    final String formattedMonthYear = DateFormat('MMMM yyyy').format(DateTime(_selectedYear, _selectedMonth));
    final int daysInCurrentMonth = DateTime(_selectedYear, _selectedMonth + 1, 0).day;

    // Filter attendance records for selected batch and month
    final monthAttendance = attendanceProv.allAttendance.where((r) {
      final matchesMonth = r.date.startsWith(monthPrefix);
      if (!matchesMonth) return false;
      if (_selectedBatch == null) return true;
      final selectedBatchId = _selectedBatch!.batchId;
      final selectedBatchName = _selectedBatch!.batchName.trim().toLowerCase();
      final selectedBatchNum = _selectedBatch!.batchNumber.trim().toLowerCase();

      return r.batchId == selectedBatchId ||
          (selectedBatchNum.isNotEmpty && r.batchNumber.trim().toLowerCase() == selectedBatchNum) ||
          (selectedBatchName.isNotEmpty && r.batchNumber.trim().toLowerCase() == selectedBatchName);
    }).toList();

    // Enrolled students in selected batch
    final batchStudents = _resolveBatchStudents(academic.students, _selectedBatch, monthAttendance);

    // Working dates (unique dates where attendance was recorded for this batch)
    final uniqueWorkingDates = monthAttendance.map((r) => r.date).toSet().toList()..sort();
    final int totalWorkingDays = uniqueWorkingDates.length;

    // Attendance stats
    final int presentCount = monthAttendance.where((r) => r.isPresent).length;
    final int absentCount = monthAttendance.where((r) => !r.isPresent).length;
    final int totalMarkedRecords = presentCount + absentCount;
    final double avgPercentage = totalMarkedRecords > 0 ? (presentCount / totalMarkedRecords * 100) : 0.0;

    // Filter students by search
    final filteredStudents = batchStudents.where((s) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase().trim();
      return s.name.toLowerCase().contains(q) || s.rollNumber.toLowerCase().contains(q);
    }).toList();

    return AdminShellScreen(
      title: 'Monthly Attendance Register & Reports',
      activeRoute: AppRoutes.adminReports,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Section Header
            _buildTopBanner(isMobile),
            const SizedBox(height: 20),

            // Filter Selectors Card + Prominent 'Export as PDF' Button
            _buildFilterCard(academic.batches, formattedMonthYear, batchStudents, monthAttendance, isMobile),
            const SizedBox(height: 20),

            // Statistics Overview
            _buildStatisticsGrid(totalWorkingDays, avgPercentage, presentCount, absentCount, isMobile, isTablet),
            const SizedBox(height: 24),

            // Tabs Header
            _buildTabsHeader(isMobile),
            const SizedBox(height: 16),

            // Tab Content
            SizedBox(
              height: 640,
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: Clean Student Attendance Summaries
                  _buildStudentSummariesTab(filteredStudents, monthAttendance, totalWorkingDays, isMobile),

                  // Tab 2: Full Monthly Matrix Table (Register format)
                  _buildMatrixRegisterTab(filteredStudents, monthAttendance, daysInCurrentMonth, uniqueWorkingDates, isMobile),

                  // Tab 3: Daily Session Logs
                  _buildSessionLogsTab(
                    monthAttendance,
                    formattedMonthYear,
                    _selectedBatch?.batchName.isNotEmpty == true
                        ? _selectedBatch!.batchName
                        : (_selectedBatch?.batchNumber.isNotEmpty == true
                            ? 'Batch ${_selectedBatch!.batchNumber}'
                            : 'All Batches'),
                    isMobile,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBanner(bool isMobile) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1D4314), Color(0xFF2E5A1C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D4314).withOpacity(0.2),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD4AF37).withOpacity(0.4), width: 1.2),
            ),
            child: const Icon(Icons.menu_book_rounded, color: Color(0xFFD4AF37), size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MASJID AL FATAH INTEGRATED DARS',
                  style: GoogleFonts.outfit(
                    fontSize: isMobile ? 15 : 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Monthly Attendance Register & Spreadsheet Matrix Export • Pulamanthole, Malappuram',
                  style: GoogleFonts.inter(
                    fontSize: isMobile ? 11 : 12,
                    color: Colors.white.withOpacity(0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterCard(
    List<BatchModel> batches,
    String formattedMonthYear,
    List<StudentModel> students,
    List<AttendanceModel> records,
    bool isMobile,
  ) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.borderLight, width: 1.2),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 14,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                // Filter Item 1: Month & Year Picker
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MONTH & YEAR',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left_rounded, size: 20, color: AppTheme.forestGreen),
                            tooltip: 'Previous Month',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            onPressed: _previousMonth,
                          ),
                          InkWell(
                            onTap: _showMonthYearDialog,
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today_rounded, size: 16, color: AppTheme.forestGreen),
                                  const SizedBox(width: 8),
                                  Text(
                                    formattedMonthYear,
                                    style: GoogleFonts.inter(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.arrow_drop_down_rounded, size: 18, color: AppTheme.textSecondary),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right_rounded, size: 20, color: AppTheme.forestGreen),
                            tooltip: 'Next Month',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            onPressed: _nextMonth,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Filter Item 2: Batch Selector Dropdown
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BATCH SELECTOR',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width - 56),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedBatch?.batchId,
                            hint: Text('Select Batch', style: GoogleFonts.inter(fontSize: 13)),
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textSecondary),
                            style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.w600, fontSize: 13),
                            items: batches.map((b) {
                              return DropdownMenuItem<String>(
                                value: b.batchId,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: AppTheme.forestGreen,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        b.batchName.isNotEmpty ? b.batchName : 'Batch ${b.batchNumber}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newId) {
                              if (newId != null) {
                                setState(() {
                                  _selectedBatch = batches.firstWhere((b) => b.batchId == newId);
                                });
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Filter Item 3: Academic Year
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ACADEMIC YEAR',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedAcademicYear,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textSecondary),
                          style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.w600, fontSize: 13),
                          items: _academicYears.map((ay) {
                            return DropdownMenuItem<String>(
                              value: ay,
                              child: Text(ay),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedAcademicYear = val);
                          },
                        ),
                      ),
                    ),
                  ],
                ),

                // Action Button: Export as PDF
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: ElevatedButton.icon(
                    onPressed: _isExporting ? null : () => _exportPdf(students, records),
                    icon: _isExporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.picture_as_pdf, color: Color(0xFFF59E0B), size: 20),
                    label: Text(
                      _isExporting ? 'Generating PDF...' : 'Export as PDF',
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1D4314), // Forest Green
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: Color(0xFFD4AF37), width: 1.4), // Amber / Gold border
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatisticsGrid(
    int totalWorkingDays,
    double avgPercentage,
    int presentCount,
    int absentCount,
    bool isMobile,
    bool isTablet,
  ) {
    final String pctDisplay = avgPercentage % 1 == 0
        ? '${avgPercentage.toInt()}%'
        : '${avgPercentage.toStringAsFixed(1)}%';

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = isMobile
            ? constraints.maxWidth
            : (isTablet ? (constraints.maxWidth - 16) / 2 : (constraints.maxWidth - 48) / 4);

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            SizedBox(
              width: cardWidth,
              child: StatCard(
                title: 'Total Working Days',
                value: '$totalWorkingDays Days',
                icon: Icons.event_available_rounded,
                iconColor: AppTheme.secondary,
                subtitle: 'Active attendance sessions',
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: StatCard(
                title: 'Average Attendance',
                value: pctDisplay,
                icon: Icons.insights_rounded,
                iconColor: avgPercentage >= 75 ? AppTheme.forestGreen : AppTheme.warning,
                subtitle: 'Batch regularity score',
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: StatCard(
                title: 'Present Count',
                value: '$presentCount',
                icon: Icons.check_circle_rounded,
                iconColor: AppTheme.success,
                subtitle: 'Total present entries',
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: StatCard(
                title: 'Absent Count',
                value: '$absentCount',
                icon: Icons.cancel_rounded,
                iconColor: AppTheme.danger,
                subtitle: 'Total recorded absences',
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTabsHeader(bool isMobile) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.borderLight, width: 1.5)),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: isMobile,
        labelColor: AppTheme.forestGreen,
        unselectedLabelColor: AppTheme.textSecondary,
        indicatorColor: AppTheme.forestGreen,
        indicatorWeight: 3,
        labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15),
        unselectedLabelStyle: GoogleFonts.outfit(fontWeight: FontWeight.w500, fontSize: 15),
        tabs: const [
          Tab(
            icon: Icon(Icons.people_alt_rounded, size: 18),
            text: 'Student Summaries',
          ),
          Tab(
            icon: Icon(Icons.grid_on_rounded, size: 18),
            text: 'Register Matrix View',
          ),
          Tab(
            icon: Icon(Icons.history_rounded, size: 18),
            text: 'Session Logs',
          ),
        ],
      ),
    );
  }

  Widget _buildStudentSummariesTab(
    List<StudentModel> students,
    List<AttendanceModel> monthRecords,
    int totalWorkingDays,
    bool isMobile,
  ) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 14 : 20),
        child: Column(
          children: [
            // Search Input
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: TextField(
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Search student by name or roll number...',
                        hintStyle: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 13),
                        prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.textSecondary, size: 18),
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${students.length} Students',
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.forestGreen),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Students List
            Expanded(
              child: students.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_outline_rounded, size: 48, color: AppTheme.textMuted.withOpacity(0.5)),
                          const SizedBox(height: 12),
                          Text(
                            'No student records found for the selected batch.',
                            style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 14),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: students.length,
                      separatorBuilder: (_, __) => const Divider(color: AppTheme.borderLight, height: 16),
                      itemBuilder: (context, index) {
                        final student = students[index];
                        final studentRecords = monthRecords.where((r) => r.studentId == student.studentId).toList();
                        final int pCount = studentRecords.where((r) => r.isPresent).length;
                        final int aCount = studentRecords.where((r) => !r.isPresent).length;
                        final int totalMarked = pCount + aCount;
                        final double pct = totalWorkingDays > 0
                            ? (pCount / totalWorkingDays * 100)
                            : (totalMarked > 0 ? (pCount / totalMarked * 100) : 0.0);

                        final String pctStr = pct % 1 == 0 ? '${pct.toInt()}%' : '${pct.toStringAsFixed(1)}%';

                        final Color statusColor = pct >= 75
                            ? AppTheme.forestGreen
                            : (pct >= 50 ? AppTheme.warning : AppTheme.danger);

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              // Avatar
                              StudentAvatar(
                                name: student.name,
                                photoUrl: student.photoUrl,
                                radius: 20,
                                showInitialsFallback: true,
                              ),
                              const SizedBox(width: 14),

                              // Name & Roll
                              Expanded(
                                flex: 3,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      student.name,
                                      style: GoogleFonts.outfit(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Roll No: ${student.rollNumber.isNotEmpty ? student.rollNumber : "N/A"} • Batch: ${student.batchName.isNotEmpty ? student.batchName : "Standard"}',
                                      style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                    ),
                                  ],
                                ),
                              ),

                              // Present Days / Working Days
                              if (!isMobile)
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$pCount / $totalWorkingDays Days Present',
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: totalWorkingDays > 0 ? (pCount / totalWorkingDays).clamp(0.0, 1.0) : 0,
                                          minHeight: 6,
                                          backgroundColor: const Color(0xFFF1F5F9),
                                          valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              const SizedBox(width: 16),

                              // Percentage Badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: statusColor.withOpacity(0.3)),
                                ),
                                child: Text(
                                  pctStr,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatrixRegisterTab(
    List<StudentModel> students,
    List<AttendanceModel> monthRecords,
    int daysInMonth,
    List<String> uniqueWorkingDates,
    bool isMobile,
  ) {
    if (students.isEmpty) {
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.borderLight),
        ),
        child: Center(
          child: Text(
            'No students to display in matrix.',
            style: GoogleFonts.inter(color: AppTheme.textMuted),
          ),
        ),
      );
    }

    final workingDaysSet = <int>{};
    for (final dateStr in uniqueWorkingDates) {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        final d = int.tryParse(parts[2]);
        if (d != null) workingDaysSet.add(d);
      }
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Register Sub-header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.table_chart_rounded, size: 18, color: AppTheme.forestGreen),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Monthly Attendance Register Spreadsheet Matrix',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Days: 1 to $daysInMonth',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Horizontal & Vertical Scrollable Table
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.vertical,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.borderLight),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Table(
                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                      border: TableBorder.all(color: const Color(0xFFCBD5E1), width: 0.6),
                      columnWidths: {
                        0: const FixedColumnWidth(36), // Sl No
                        1: const FixedColumnWidth(140), // Student Name
                        for (int i = 0; i < daysInMonth; i++)
                          (i + 2): const FixedColumnWidth(30), // Day cells
                        (daysInMonth + 2): const FixedColumnWidth(46), // Present (P)
                        (daysInMonth + 3): const FixedColumnWidth(46), // Absent (A)
                        (daysInMonth + 4): const FixedColumnWidth(54), // %
                      },
                      children: [
                        // Header Row
                        TableRow(
                          decoration: const BoxDecoration(color: Color(0xFF2E5A1C)),
                          children: [
                            _buildMatrixHeaderCell('SL'),
                            _buildMatrixHeaderCell('Student Name', alignLeft: true),
                            for (int d = 1; d <= daysInMonth; d++)
                              _buildMatrixHeaderCell('$d'),
                            _buildMatrixHeaderCell('P'),
                            _buildMatrixHeaderCell('A'),
                            _buildMatrixHeaderCell('%'),
                          ],
                        ),

                        // Student Rows
                        ...students.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final st = entry.value;
                          final isEven = idx % 2 == 0;

                          int pCount = 0;
                          int aCount = 0;
                          final Map<int, String> statusMap = {};

                          for (int d = 1; d <= daysInMonth; d++) {
                            final dateStr = '$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
                            final matches = monthRecords.where((r) => r.studentId == st.studentId && r.date == dateStr).toList();

                            if (matches.isNotEmpty) {
                              if (matches.any((r) => r.isPresent)) {
                                statusMap[d] = 'P';
                                pCount++;
                              } else {
                                statusMap[d] = 'A';
                                aCount++;
                              }
                            } else if (workingDaysSet.contains(d)) {
                              statusMap[d] = 'A';
                              aCount++;
                            } else {
                              statusMap[d] = '-';
                            }
                          }

                          final totalMarked = pCount + aCount;
                          final pct = totalMarked > 0 ? (pCount / totalMarked * 100) : 0.0;
                          final pctStr = pct % 1 == 0 ? '${pct.toInt()}%' : '${pct.toStringAsFixed(1)}%';

                          return TableRow(
                            decoration: BoxDecoration(color: isEven ? Colors.white : const Color(0xFFF8FAFC)),
                            children: [
                              // Sl No
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Center(
                                  child: Text('${idx + 1}', style: GoogleFonts.inter(fontSize: 10, color: AppTheme.textSecondary)),
                                ),
                              ),

                              // Name
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                child: Text(
                                  st.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                ),
                              ),

                              // Days 1..daysInMonth
                              for (int d = 1; d <= daysInMonth; d++)
                                _buildMatrixDayCell(statusMap[d] ?? '-'),

                              // Present
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Center(
                                  child: Text(
                                    '$pCount',
                                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.forestGreen),
                                  ),
                                ),
                              ),

                              // Absent
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Center(
                                  child: Text(
                                    '$aCount',
                                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.danger),
                                  ),
                                ),
                              ),

                              // Percentage
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Center(
                                  child: Text(
                                    pctStr,
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: pct >= 75 ? AppTheme.forestGreen : (pct >= 50 ? AppTheme.warning : AppTheme.danger),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatrixHeaderCell(String label, {bool alignLeft = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      alignment: alignLeft ? Alignment.centerLeft : Alignment.center,
      child: Text(
        label,
        textAlign: alignLeft ? TextAlign.left : TextAlign.center,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildMatrixDayCell(String status) {
    Color bg;
    Color textCol;

    if (status == 'P') {
      bg = const Color(0xFFE8F5E9);
      textCol = const Color(0xFF1B5E20);
    } else if (status == 'A') {
      bg = const Color(0xFFFFEBEE);
      textCol = const Color(0xFFC62828);
    } else {
      bg = Colors.transparent;
      textCol = const Color(0xFF94A3B8);
    }

    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(vertical: 4),
      alignment: Alignment.center,
      child: Text(
        status,
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: (status == 'P' || status == 'A') ? FontWeight.bold : FontWeight.normal,
          color: textCol,
        ),
      ),
    );
  }

  Widget _buildSessionLogsTab(
    List<AttendanceModel> monthRecords,
    String monthLabel,
    String batchLabel,
    bool isMobile,
  ) {
    final sortedLogs = List<AttendanceModel>.from(monthRecords)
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

    final count = sortedLogs.length;
    final countLabel = count == 1 ? '1 Record' : '$count Records';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'Session Logs',
                  style: GoogleFonts.outfit(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTint,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    'Session Logs ($countLabel)',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.forestGreen,
                    ),
                  ),
                ),
              ],
            ),
            AttendanceRecordActions.buildBulkDeleteButton(
              count: count,
              isFiltered: true,
              onPressed: sortedLogs.isEmpty
                  ? null
                  : () => AttendanceRecordActions.confirmAndBulkDelete(
                        context,
                        sortedLogs,
                        filterSummary: '$monthLabel • $batchLabel',
                      ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: sortedLogs.isEmpty
              ? Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: Center(
                    child: Text(
                      'No individual session records logged for this month.',
                      style: GoogleFonts.inter(color: AppTheme.textMuted),
                    ),
                  ),
                )
              : Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(isMobile ? 12 : 16),
                    child: ListView.separated(
                      itemCount: sortedLogs.length,
                      separatorBuilder: (_, __) =>
                          const Divider(color: AppTheme.borderLight, height: 16),
                      itemBuilder: (context, index) {
                        final rec = sortedLogs[index];
                        return Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                rec.date,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rec.studentName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Roll: ${rec.rollNumber} • Batch: ${rec.batchNumber}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  if (rec.remarks.isNotEmpty)
                                    Text(
                                      rec.remarks,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 10.5,
                                        fontStyle: FontStyle.italic,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            AttendanceRecordActions.buildStatusBadge(
                              rec.status,
                              compact: true,
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: AppTheme.primary,
                              ),
                              tooltip: 'Edit Attendance',
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  AttendanceRecordActions.showEditDialog(
                                context,
                                rec,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AppTheme.danger,
                              ),
                              tooltip: 'Delete Attendance',
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  AttendanceRecordActions.confirmAndDelete(
                                context,
                                rec,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
