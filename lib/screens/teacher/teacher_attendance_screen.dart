import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:intl/intl.dart';
import 'teacher_shell_screen.dart';
import '../../providers/auth_provider.dart';
import '../../providers/academic_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../services/firestore_service.dart';
import '../../models/class_model.dart';
import '../../models/student_model.dart';
import '../../models/attendance_model.dart';
import '../../widgets/attendance_toggle_button.dart';
import '../../widgets/attendance_record_actions.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../utils/cloudinary_utils.dart';

class TeacherAttendanceScreen extends StatefulWidget {
  final ClassModel? classModel;

  const TeacherAttendanceScreen({
    super.key,
    this.classModel,
  });

  @override
  State<TeacherAttendanceScreen> createState() => _TeacherAttendanceScreenState();
}

class _TeacherAttendanceScreenState extends State<TeacherAttendanceScreen> {
  ClassModel? _activeClass;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  bool _isCheckingPastLogs = false;
  bool _hasExistingLogsForDate = false;
  bool _historySelectedDateOnly = true;
  final FirestoreService _firestoreService = FirestoreService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAttendanceSession();
    });
  }

  TimeOfDay _parseTimeOfDay(String timeStr) {
    if (timeStr.trim().isEmpty) return TimeOfDay.now();
    final mins = ClassModel.parseTimeToMinutes(timeStr);
    if (mins >= 0 && mins < 1440) {
      return TimeOfDay(hour: mins ~/ 60, minute: mins % 60);
    }
    try {
      final dt = DateFormat('h:mm a').parse(timeStr.trim());
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {
      return TimeOfDay.now();
    }
  }

  void _initAttendanceSession() {
    final academic = Provider.of<AcademicProvider>(context, listen: false);
    final attendanceProv = Provider.of<AttendanceProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);

    ClassModel? targetClass = widget.classModel;
    if (targetClass == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is ClassModel) {
        targetClass = args;
      } else {
        final teacherClasses = academic.classes.where(
          (c) => c.teacherId == auth.currentUser?.uid || c.teacherName == auth.currentUser?.name,
        ).toList()
          ..sort(ClassModel.compareByStartTime);
        if (teacherClasses.isNotEmpty) {
          targetClass = teacherClasses.first;
        } else if (academic.classes.isNotEmpty) {
          targetClass = academic.classes.first;
        }
      }
    }

    if (targetClass != null && targetClass.startTime.isNotEmpty) {
      _selectedTime = _parseTimeOfDay(targetClass.startTime);
    }

    setState(() {
      _activeClass = targetClass;
    });

    if (targetClass != null) {
      final students = academic.students
          .where((s) => s.batchId == targetClass!.batchId)
          .toList()
        ..sort(StudentModel.compareByRollNumber);
      final existingLogs = attendanceProv.allAttendance.where((a) => a.classId == targetClass!.classId).toList();
      attendanceProv.initializeAttendanceSession(
        targetClass,
        students,
        existingLogs,
        sessionDate: _selectedDate,
      );
      _checkAndSyncAttendanceForDate(_selectedDate, targetClass);
    }
  }

  Future<void> _checkAndSyncAttendanceForDate(DateTime date, ClassModel targetClass) async {
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    final attendanceProv = Provider.of<AttendanceProvider>(context, listen: false);

    setState(() {
      _isCheckingPastLogs = true;
    });

    try {
      final remoteLogs = await _firestoreService.getClassAttendanceForDate(targetClass.classId, dateStr);

      final streamLogs = attendanceProv.allAttendance.where((a) {
        if (a.classId != targetClass.classId) return false;
        final aDateStr = a.date.isNotEmpty ? a.date : DateFormat('yyyy-MM-dd').format(a.markedAt);
        return aDateStr == dateStr;
      }).toList();

      final List<AttendanceModel> effectiveLogs = remoteLogs.isNotEmpty ? remoteLogs : streamLogs;

      if (mounted) {
        setState(() {
          _hasExistingLogsForDate = effectiveLogs.isNotEmpty;
        });
        attendanceProv.syncSessionForDate(
          date: date,
          allRecords: effectiveLogs,
          defaultStatus: 'present',
        );
      }
    } catch (_) {
      if (mounted) {
        final streamLogs = attendanceProv.allAttendance.where((a) {
          if (a.classId != targetClass.classId) return false;
          final aDateStr = a.date.isNotEmpty ? a.date : DateFormat('yyyy-MM-dd').format(a.markedAt);
          return aDateStr == dateStr;
        }).toList();
        setState(() {
          _hasExistingLogsForDate = streamLogs.isNotEmpty;
        });
        attendanceProv.syncSessionForDate(
          date: date,
          allRecords: streamLogs,
          defaultStatus: 'present',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingPastLogs = false;
        });
      }
    }
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = today.subtract(const Duration(days: 90));
    final initial = _selectedDate.isAfter(today)
        ? today
        : (_selectedDate.isBefore(firstDate) ? firstDate : _selectedDate);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: today,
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

    if (picked != null &&
        (picked.year != _selectedDate.year ||
            picked.month != _selectedDate.month ||
            picked.day != _selectedDate.day)) {
      setState(() {
        _selectedDate = picked;
      });
      final classModel = _activeClass ?? widget.classModel;
      if (classModel != null) {
        await _checkAndSyncAttendanceForDate(picked, classModel);
      }
    }
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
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

    if (picked != null && picked != _selectedTime) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  Future<void> _saveAttendanceAction() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final attendanceProv = Provider.of<AttendanceProvider>(context, listen: false);
    final teacherUid = authProvider.currentUser?.uid ?? '';
    final wasExisting = _hasExistingLogsForDate;

    final ok = await attendanceProv.saveAttendance(
      teacherId: teacherUid,
      sessionDate: _selectedDate,
      sessionTime: _selectedTime,
    );

    if (ok && mounted) {
      setState(() {
        _hasExistingLogsForDate = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(wasExisting ? 'Attendance updated successfully' : 'Attendance saved successfully'),
          backgroundColor: AppTheme.success,
        ),
      );
    } else if (!ok && mounted) {
      final err = attendanceProv.errorMessage ?? 'Failed to save attendance';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: AppTheme.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final attendanceProv = Provider.of<AttendanceProvider>(context);

    final classModel = _activeClass ?? widget.classModel;
    if (classModel == null) {
      return const TeacherShellScreen(
        title: 'Mark Attendance',
        activeRoute: AppRoutes.teacherClasses,
        child: Center(
          child: Text('No class selected or assigned.'),
        ),
      );
    }
    final students = attendanceProv.classStudents;
    final stateMap = attendanceProv.localAttendanceState;

    final presentCount = stateMap.values.where((st) => st == 'present').length;
    final absentCount = students.length - presentCount;

    final teacherName = classModel.teacherName.isNotEmpty ? classModel.teacherName : (authProvider.currentUser?.name ?? '');

    final isMobile = MediaQuery.of(context).size.width < 650;

    return TeacherShellScreen(
      title: 'Mark Attendance',
      activeRoute: AppRoutes.teacherClasses,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          isMobile ? 12 : 24,
          isMobile ? 14 : 24,
          isMobile ? 12 : 24,
          isMobile ? 104 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Class Details Header Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.borderLight),
              ),
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 16 : 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isMobile) ...[
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary),
                            onPressed: () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              } else {
                                Navigator.pushReplacementNamed(context, AppRoutes.teacherDashboard);
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mark Attendance',
                                  style: GoogleFonts.inter(fontSize: 13, color: AppTheme.primary, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  classModel.className,
                                  style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                ),
                                Text(
                                  'Subject: ${classModel.subject}',
                                  style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Row(
                              children: [
                                Text('Present: ', style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 13)),
                                Text('$presentCount', style: GoogleFonts.outfit(color: AppTheme.success, fontWeight: FontWeight.bold, fontSize: 16)),
                              ],
                            ),
                            Container(width: 1, height: 16, color: AppTheme.borderLight),
                            Row(
                              children: [
                                Text('Absent: ', style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 13)),
                                Text('$absentCount', style: GoogleFonts.outfit(color: AppTheme.danger, fontWeight: FontWeight.bold, fontSize: 16)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ] else
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary),
                            onPressed: () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              } else {
                                Navigator.pushReplacementNamed(context, AppRoutes.teacherDashboard);
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mark Attendance',
                                  style: GoogleFonts.inter(fontSize: 13, color: AppTheme.primary, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  classModel.className,
                                  style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                ),
                                Text(
                                  'Subject: ${classModel.subject}',
                                  style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                          // Quick Stats Pill
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Row(
                              children: [
                                Text('Present: ', style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 13)),
                                Text('$presentCount', style: GoogleFonts.outfit(color: AppTheme.success, fontWeight: FontWeight.bold, fontSize: 16)),
                                const SizedBox(width: 12),
                                Text('Absent: ', style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 13)),
                                Text('$absentCount', style: GoogleFonts.outfit(color: AppTheme.danger, fontWeight: FontWeight.bold, fontSize: 16)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    const Divider(color: AppTheme.borderLight, height: 28),

                    // Batch & Schedule Details Row
                    Wrap(
                      spacing: 16,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildDetailChip(Icons.auto_awesome_motion_rounded, 'Batch', classModel.batchName),
                        _buildDetailChip(Icons.numbers_rounded, 'Batch Number', classModel.batchNumber),
                        _buildEditableDateChip(),
                        _buildEditableTimeChip(classModel),
                        _buildDetailChip(Icons.person_outline_rounded, 'Teacher', teacherName),
                        if (classModel.room.isNotEmpty) _buildDetailChip(Icons.room_outlined, 'Room', classModel.room),
                        if (_hasExistingLogsForDate)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryTint,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.history_rounded, size: 15, color: AppTheme.primary),
                                const SizedBox(width: 5),
                                Text(
                                  'Existing Logs Loaded',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Toolbar & Bulk Actions
            if (isMobile) ...[
              Text(
                'Student Roster (${students.length})',
                style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => attendanceProv.setAllAttendance('present'),
                    icon: const Icon(Icons.done_all_rounded, color: AppTheme.success, size: 18),
                    label: const Text('All Present', style: TextStyle(color: AppTheme.success)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppTheme.success),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => attendanceProv.setAllAttendance('absent'),
                    icon: const Icon(Icons.clear_all_rounded, color: AppTheme.danger, size: 18),
                    label: const Text('All Absent', style: TextStyle(color: AppTheme.danger)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppTheme.danger),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: (attendanceProv.isSaving || _isCheckingPastLogs)
                          ? null
                          : _saveAttendanceAction,
                      icon: attendanceProv.isSaving
                          ? const SpinKitThreeBounce(color: Colors.white, size: 16)
                          : const Icon(Icons.save_rounded),
                      label: Text(_hasExistingLogsForDate ? 'Update Attendance' : 'Save Attendance'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ] else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Student Roster (${students.length})',
                    style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => attendanceProv.setAllAttendance('present'),
                        icon: const Icon(Icons.done_all_rounded, color: AppTheme.success, size: 18),
                        label: const Text('Mark All Present', style: TextStyle(color: AppTheme.success)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.success),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: () => attendanceProv.setAllAttendance('absent'),
                        icon: const Icon(Icons.clear_all_rounded, color: AppTheme.danger, size: 18),
                        label: const Text('Mark All Absent', style: TextStyle(color: AppTheme.danger)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.danger),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(width: 16),
                      ElevatedButton.icon(
                        onPressed: (attendanceProv.isSaving || _isCheckingPastLogs)
                            ? null
                            : _saveAttendanceAction,
                        icon: attendanceProv.isSaving
                            ? const SpinKitThreeBounce(color: Colors.white, size: 16)
                            : const Icon(Icons.save_rounded),
                        label: Text(_hasExistingLogsForDate ? 'Update Attendance' : 'Save Attendance'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            if (_isCheckingPastLogs) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(
                minHeight: 3,
                color: AppTheme.primary,
                backgroundColor: AppTheme.primaryTint,
              ),
            ],
            const SizedBox(height: 16),

            // Student Roster List Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.borderLight),
              ),
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 10 : 16),
                child: students.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text('No students found in this batch.', style: GoogleFonts.inter(color: AppTheme.textMuted)),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: students.length,
                        separatorBuilder: (_, __) => const Divider(color: AppTheme.borderLight),
                        itemBuilder: (context, index) {
                          final st = students[index];
                          final status = stateMap[st.studentId] ?? 'absent';
                          final isPresent = status == 'present';

                          return ListTile(
                            contentPadding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 12, vertical: 4),
                            horizontalTitleGap: isMobile ? 10 : 14,
                            leading: _AttendanceStudentAvatar(student: st),
                            title: Text(
                              st.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                            ),
                            subtitle: Text(
                              'Roll No: ${st.rollNumber} • ${isPresent ? 'PRESENT' : 'ABSENT'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: isPresent ? AppTheme.success : AppTheme.danger,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            trailing: AttendanceToggleButton(
                              isPresent: isPresent,
                              onTap: () => attendanceProv.toggleAttendance(st.studentId),
                            ),
                          );
                        },
                      ),
              ),
            ),
            const SizedBox(height: 22),

            // Recorded Attendance History for Edit & Delete
            _buildRecordedHistorySection(classModel, attendanceProv, isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildRecordedHistorySection(
    ClassModel classModel,
    AttendanceProvider attendanceProv,
    bool isMobile,
  ) {
    final selectedDateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final classLogs = attendanceProv.allAttendance.where((a) {
      if (a.classId != classModel.classId) return false;
      if (_historySelectedDateOnly && a.date != selectedDateStr) return false;
      return true;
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

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 12 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recorded Attendance History (${classLogs.length})',
                      style: GoogleFonts.outfit(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      _historySelectedDateOnly
                          ? 'Logs recorded on $selectedDateStr'
                          : 'All saved logs for ${classModel.subject.isNotEmpty ? classModel.subject : classModel.className}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('Selected Date'),
                      selected: _historySelectedDateOnly,
                      selectedColor: AppTheme.primaryTint,
                      labelStyle: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: _historySelectedDateOnly
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _historySelectedDateOnly
                            ? AppTheme.primary
                            : AppTheme.textSecondary,
                      ),
                      onSelected: (_) =>
                          setState(() => _historySelectedDateOnly = true),
                    ),
                    ChoiceChip(
                      label: const Text('All Dates'),
                      selected: !_historySelectedDateOnly,
                      selectedColor: AppTheme.primaryTint,
                      labelStyle: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: !_historySelectedDateOnly
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: !_historySelectedDateOnly
                            ? AppTheme.primary
                            : AppTheme.textSecondary,
                      ),
                      onSelected: (_) =>
                          setState(() => _historySelectedDateOnly = false),
                    ),
                    AttendanceRecordActions.buildBulkDeleteButton(
                      count: classLogs.length,
                      isFiltered: _historySelectedDateOnly,
                      onPressed: classLogs.isEmpty
                          ? null
                          : () async {
                              final subjectTitle =
                                  classModel.subject.isNotEmpty
                                      ? classModel.subject
                                      : classModel.className;
                              final scopeText = _historySelectedDateOnly
                                  ? '$subjectTitle • $selectedDateStr'
                                  : '$subjectTitle • All Dates';
                              final deleted = await AttendanceRecordActions
                                  .confirmAndBulkDelete(
                                context,
                                classLogs,
                                filterSummary: scopeText,
                              );
                              if (deleted && mounted) {
                                await _checkAndSyncAttendanceForDate(
                                  _selectedDate,
                                  classModel,
                                );
                              }
                            },
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (classLogs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 22),
                child: Text(
                  _historySelectedDateOnly
                      ? 'No saved attendance records for $selectedDateStr yet.'
                      : 'No saved attendance records found for this class.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppTheme.textMuted,
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: classLogs.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final rec = classLogs[index];
                  return Container(
                    padding: const EdgeInsets.all(12),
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
                            Expanded(
                              child: Text(
                                rec.studentName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimary,
                                ),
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
                              onPressed: () async {
                                final updated =
                                    await AttendanceRecordActions.showEditDialog(
                                  context,
                                  rec,
                                );
                                if (updated && mounted) {
                                  await _checkAndSyncAttendanceForDate(
                                    _selectedDate,
                                    classModel,
                                  );
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AppTheme.danger,
                              ),
                              tooltip: 'Delete Attendance',
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                final deleted =
                                    await AttendanceRecordActions.confirmAndDelete(
                                  context,
                                  rec,
                                );
                                if (deleted && mounted) {
                                  await _checkAndSyncAttendanceForDate(
                                    _selectedDate,
                                    classModel,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            Text(
                              'Roll: ${rec.rollNumber.isNotEmpty ? rec.rollNumber : '-'}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppTheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Date: ${rec.date}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            if (rec.startTime.isNotEmpty)
                              Text(
                                'Time: ${rec.startTime}${rec.endTime.isNotEmpty ? ' - ${rec.endTime}' : ''}',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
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
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailChip(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppTheme.primary),
          const SizedBox(width: 6),
          Text('$label: ', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditableDateChip() {
    final now = DateTime.now();
    final isToday = _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
    final formattedDate = DateFormat('dd MMM yyyy').format(_selectedDate);
    final dateDisplay = isToday ? 'Today ($formattedDate)' : formattedDate;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _selectDate,
        borderRadius: BorderRadius.circular(8),
        hoverColor: AppTheme.primary.withValues(alpha: 0.08),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isToday ? AppTheme.primaryTint.withValues(alpha: 0.5) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isToday ? AppTheme.primary.withValues(alpha: 0.4) : AppTheme.borderLight,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.calendar_today_rounded, size: 16, color: AppTheme.primary),
              const SizedBox(width: 6),
              Text(
                'Date: ',
                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
              ),
              Flexible(
                child: Text(
                  dateDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_drop_down_rounded, size: 18, color: AppTheme.primary),
              if (_isCheckingPastLogs) ...[
                const SizedBox(width: 6),
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditableTimeChip(ClassModel classModel) {
    final timeStr = _selectedTime.format(context);
    final displayTime = classModel.endTime.isNotEmpty ? '$timeStr - ${classModel.endTime}' : timeStr;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _selectTime,
        borderRadius: BorderRadius.circular(8),
        hoverColor: AppTheme.primary.withValues(alpha: 0.08),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.access_time_rounded, size: 16, color: AppTheme.primary),
              const SizedBox(width: 6),
              Text(
                'Time: ',
                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
              ),
              Flexible(
                child: Text(
                  displayTime,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_drop_down_rounded, size: 18, color: AppTheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttendanceStudentAvatar extends StatefulWidget {
  final StudentModel student;

  const _AttendanceStudentAvatar({
    required this.student,
  });

  @override
  State<_AttendanceStudentAvatar> createState() => _AttendanceStudentAvatarState();
}

class _AttendanceStudentAvatarState extends State<_AttendanceStudentAvatar> {
  bool _imageLoadFailed = false;

  @override
  void didUpdateWidget(covariant _AttendanceStudentAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.student.photoUrl != widget.student.photoUrl) {
      _imageLoadFailed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final photoUrl = widget.student.photoUrl.trim();
    final hasValidPhoto = photoUrl.isNotEmpty && photoUrl.startsWith('http') && !_imageLoadFailed;

    // Fallback badge with student's roll number or person icon
    Widget fallbackBadge = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppTheme.primaryTint,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
      ),
      child: Center(
        child: widget.student.rollNumber.isNotEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.student.rollNumber,
                    maxLines: 1,
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              )
            : const Icon(
                Icons.person_rounded,
                size: 22,
                color: AppTheme.primary,
              ),
      ),
    );

    if (!hasValidPhoto) {
      return fallbackBadge;
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
      ),
      child: CircleAvatar(
        radius: 22,
        backgroundColor: AppTheme.primaryTint,
        backgroundImage: NetworkImage(optimizeCloudinaryUrl(photoUrl, width: 300)),
        onBackgroundImageError: (exception, stackTrace) {
          if (mounted) {
            setState(() {
              _imageLoadFailed = true;
            });
          }
        },
      ),
    );
  }
}
