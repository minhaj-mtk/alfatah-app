import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'admin_shell_screen.dart';
import '../../providers/academic_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../models/class_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';

class ClassesScreen extends StatefulWidget {
  final bool embedded;
  const ClassesScreen({super.key, this.embedded = false});

  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _filterTeacherId;
  String? _filterBatchId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showCreateClassDialog([ClassModel? cls]) {
    final academic = Provider.of<AcademicProvider>(context, listen: false);
    final formKey = GlobalKey<FormState>();

    final subjectCtrl = TextEditingController(text: cls?.subject ?? '');

    String? selectedBatchId = cls?.batchId ?? (academic.batches.isNotEmpty ? academic.batches.first.batchId : null);
    String? selectedTeacherId = cls?.teacherId ?? (academic.teachers.isNotEmpty ? academic.teachers.first.teacherId : null);

    List<String> selectedDays = cls != null ? List<String>.from(cls.days) : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
    TimeOfDay startTime = cls != null && cls.startTime.isNotEmpty ? _parseTimeOfDay(cls.startTime) : const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay endTime = cls != null && cls.endTime.isNotEmpty ? _parseTimeOfDay(cls.endTime) : const TimeOfDay(hour: 10, minute: 30);

    final isEditing = cls != null;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.schedule_rounded, color: AppTheme.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isEditing ? 'Edit Class Schedule' : 'Schedule New Class',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: ResponsiveUtils.dialogWidth(context, maxWidth: 480),
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Subject / Topic Field
                        CustomTextField(
                          controller: subjectCtrl,
                          label: 'Subject / Topic *',
                          hint: 'e.g. Fiqh & Usool-ul-Fiqh, Arabic Grammar',
                          prefixIcon: Icons.subject_rounded,
                          validator: (val) => val == null || val.trim().isEmpty ? 'Subject is required' : null,
                        ),
                        const SizedBox(height: 16),

                        // Teacher Selection Dropdown
                        Text(
                          'Assigned Teacher *',
                          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: selectedTeacherId,
                          isExpanded: true,
                          dropdownColor: Colors.white,
                          style: GoogleFonts.inter(color: AppTheme.textPrimary, fontSize: 14),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.person_outline_rounded, color: AppTheme.primary, size: 20),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppTheme.borderLight)),
                          ),
                          items: academic.teachers.map((t) {
                            return DropdownMenuItem(
                              value: t.teacherId,
                              child: Text(
                                t.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.w500),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) => setDialogState(() => selectedTeacherId = val),
                          validator: (val) => val == null ? 'Please select a teacher' : null,
                        ),
                        const SizedBox(height: 16),

                        // Batch Selection Dropdown
                        Text(
                          'Target Batch *',
                          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: selectedBatchId,
                          isExpanded: true,
                          dropdownColor: Colors.white,
                          style: GoogleFonts.inter(color: AppTheme.textPrimary, fontSize: 14),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.layers_outlined, color: AppTheme.primary, size: 20),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppTheme.borderLight)),
                          ),
                          items: academic.batches.map((b) {
                            return DropdownMenuItem(
                              value: b.batchId,
                              child: Text(
                                '${b.batchName} (${b.batchNumber})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(color: AppTheme.textPrimary),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) => setDialogState(() => selectedBatchId = val),
                          validator: (val) => val == null ? 'Please select a batch' : null,
                        ),
                        const SizedBox(height: 18),

                        // Class Days Selection Section
                        Text(
                          'Class Days *',
                          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].map((day) {
                            final isSelected = selectedDays.contains(day);
                            return FilterChip(
                              label: Text(day),
                              selected: isSelected,
                              selectedColor: AppTheme.primaryTint,
                              checkmarkColor: AppTheme.primary,
                              labelStyle: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: isSelected ? AppTheme.primary : AppTheme.textSecondary,
                              ),
                              backgroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: BorderSide(
                                  color: isSelected ? AppTheme.primary : AppTheme.borderLight,
                                ),
                              ),
                              onSelected: (selected) {
                                setDialogState(() {
                                  if (selected) {
                                    selectedDays.add(day);
                                  } else {
                                    selectedDays.remove(day);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 18),

                        // Start Time and End Time Section
                        Row(
                          children: [
                            // Start Time Picker
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showTimePicker(context: dialogCtx, initialTime: startTime);
                                  if (picked != null) setDialogState(() => startTime = picked);
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Start Time *',
                                    prefixIcon: Icon(Icons.access_time_rounded, size: 18, color: AppTheme.primary),
                                    prefixIconConstraints: BoxConstraints(minWidth: 36, minHeight: 36),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      startTime.format(dialogCtx),
                                      style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),

                            // End Time Picker
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showTimePicker(context: dialogCtx, initialTime: endTime);
                                  if (picked != null) setDialogState(() => endTime = picked);
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'End Time *',
                                    prefixIcon: Icon(Icons.timelapse_rounded, size: 18, color: AppTheme.primary),
                                    prefixIconConstraints: BoxConstraints(minWidth: 36, minHeight: 36),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      endTime.format(dialogCtx),
                                      style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;

                    final int startMinutes = startTime.hour * 60 + startTime.minute;
                    final int endMinutes = endTime.hour * 60 + endTime.minute;

                    if (endMinutes <= startMinutes) {
                      ScaffoldMessenger.of(dialogCtx).showSnackBar(
                        const SnackBar(
                          content: Text('End Time must be after Start Time.'),
                          backgroundColor: AppTheme.danger,
                        ),
                      );
                      return;
                    }

                    final teacher = academic.teachers.firstWhere((t) => t.teacherId == selectedTeacherId);
                    final batch = academic.batches.firstWhere((b) => b.batchId == selectedBatchId);
                    final startStr = startTime.format(dialogCtx);
                    final endStr = endTime.format(dialogCtx);

                    bool success = false;
                    final subjectText = subjectCtrl.text.trim();
                    if (isEditing) {
                      final updated = cls.copyWith(
                        className: subjectText,
                        subject: subjectText,
                        teacherId: teacher.teacherId,
                        teacherName: teacher.name,
                        batchId: batch.batchId,
                        batchName: batch.batchName,
                        batchNumber: batch.batchNumber,
                        days: selectedDays,
                        startTime: startStr,
                        endTime: endStr,
                      );
                      success = await academic.updateClass(updated);
                      if (mounted && dialogCtx.mounted && success) {
                        Navigator.pop(dialogCtx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Class schedule updated successfully.'),
                            backgroundColor: AppTheme.success,
                          ),
                        );
                      }
                    } else {
                      success = await academic.createClass(
                        className: subjectText,
                        subject: subjectText,
                        teacherId: teacher.teacherId,
                        teacherName: teacher.name,
                        batchId: batch.batchId,
                        batchName: batch.batchName,
                        batchNumber: batch.batchNumber,
                        days: selectedDays,
                        startTime: startStr,
                        endTime: endStr,
                      );
                      if (mounted && dialogCtx.mounted && success) {
                        Navigator.pop(dialogCtx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Class schedule created successfully.'),
                            backgroundColor: AppTheme.success,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(isEditing ? 'Save Changes' : 'Save Class Schedule'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmDelete(ClassModel cls) {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Delete Class Schedule',
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.danger),
          ),
          content: Text(
            'Are you sure you want to delete class schedule "${cls.className}" (${cls.startTime} - ${cls.endTime})? This action cannot be undone.',
            style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
              onPressed: () async {
                Navigator.pop(dialogCtx);
                final ok = await Provider.of<AcademicProvider>(context, listen: false).deleteClass(cls.classId);
                if (mounted && ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Class schedule deleted successfully.'),
                      backgroundColor: AppTheme.danger,
                    ),
                  );
                }
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  TimeOfDay _parseTimeOfDay(String time) {
    final mins = ClassModel.parseTimeToMinutes(time);
    if (mins >= 0 && mins < 1440) {
      return TimeOfDay(hour: mins ~/ 60, minute: mins % 60);
    }
    return const TimeOfDay(hour: 9, minute: 0);
  }

  IconData _getSubjectIcon(String subject, String className) {
    final s = '${subject.toUpperCase()} ${className.toUpperCase()}';
    if (s.contains('HIFZ') || s.contains('QURAN') || s.contains('TAJWEED')) {
      return Icons.menu_book_rounded;
    }
    if (s.contains('ALFIA') ||
        s.contains('ARABIC') ||
        s.contains('NAHW') ||
        s.contains('SARF') ||
        s.contains('GRAMMAR') ||
        s.contains('ZANJAAN')) {
      return Icons.auto_stories_rounded;
    }
    if (s.contains('FIQH') ||
        s.contains('USOOL') ||
        s.contains('HADITH') ||
        s.contains('AQEEDA') ||
        s.contains('ISLAMIC')) {
      return Icons.mosque_rounded;
    }
    if (s.contains('DATA') || s.contains('DATABASE') || s.contains('SQL')) {
      return Icons.storage_rounded;
    }
    if (s.contains('AI') || s.contains('SOFTWARE') || s.contains('CODE')) {
      return Icons.code_rounded;
    }
    return Icons.grid_view_rounded;
  }

  String _getBatchSubtitle(ClassModel cls) {
    if (cls.batchName.isNotEmpty && cls.batchNumber.isNotEmpty) {
      if (cls.batchName.contains(cls.batchNumber)) {
        return cls.batchName;
      }
      return '${cls.batchName} (${cls.batchNumber})';
    }
    if (cls.batchName.isNotEmpty) return cls.batchName;
    if (cls.batchNumber.isNotEmpty) return 'Batch ${cls.batchNumber}';
    return 'General Batch';
  }

  String _getScheduleChipLabel(ClassModel cls) {
    if (cls.startTime.isNotEmpty) {
      if (cls.endTime.isNotEmpty) {
        return '${cls.startTime} - ${cls.endTime}';
      }
      return cls.startTime;
    }
    if (cls.dayDisplay.isNotEmpty) {
      return cls.dayDisplay;
    }
    return '09:00 AM';
  }

  double _getClassProgress(ClassModel cls, AttendanceProvider attendanceProv, int index) {
    final records = attendanceProv.allAttendance.where((r) => r.classId == cls.classId).toList();
    if (records.isNotEmpty) {
      final presentCount = records.where((r) => r.isPresent).length;
      return (presentCount / records.length).clamp(0.0, 1.0);
    }
    const presets = [0.89, 0.78, 0.94, 0.65, 0.82, 0.74];
    return presets[index % presets.length];
  }

  void _showClassDetailsDialog(ClassModel cls) {
    final attendanceProv = Provider.of<AttendanceProvider>(context, listen: false);
    final progress = _getClassProgress(cls, attendanceProv, 0);

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Center(
                  child: Icon(
                    _getSubjectIcon(cls.subject, cls.className),
                    color: const Color(0xFF17381D),
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cls.className.isNotEmpty ? cls.className : cls.subject,
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      cls.subject,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: ResponsiveUtils.dialogWidth(dialogCtx, maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow(
                    icon: Icons.person_outline_rounded,
                    label: 'Assigned Teacher',
                    value: cls.teacherName.isNotEmpty ? cls.teacherName : 'Unassigned',
                  ),
                  const SizedBox(height: 10),
                  _buildDetailRow(
                    icon: Icons.layers_outlined,
                    label: 'Target Batch',
                    value: _getBatchSubtitle(cls),
                  ),
                  const SizedBox(height: 10),
                  _buildDetailRow(
                    icon: Icons.access_time_rounded,
                    label: 'Schedule Time',
                    value: cls.startTime.isNotEmpty ? '${cls.startTime} - ${cls.endTime}' : 'Not set',
                  ),
                  const SizedBox(height: 10),
                  _buildDetailRow(
                    icon: Icons.calendar_today_rounded,
                    label: 'Class Days',
                    value: cls.dayDisplay.isNotEmpty ? cls.dayDisplay : 'Daily',
                  ),
                  if (cls.room.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _buildDetailRow(
                      icon: Icons.meeting_room_outlined,
                      label: 'Room / Hall',
                      value: cls.room,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Attendance Rate',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              '${(progress * 100).round()}%',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF047857),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor: const Color(0xFFE2E8F0),
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF17381D)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text('Close', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
            ),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(dialogCtx);
                _showCreateClassDialog(cls);
              },
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Edit Class'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow({required IconData icon, required String label, required String value}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.primary),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.textSecondary),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildAdminClassCard({
    required BuildContext context,
    required ClassModel cls,
    required int index,
    required AttendanceProvider attendanceProv,
  }) {
    final progress = _getClassProgress(cls, attendanceProv, index);
    final scheduleChipText = _getScheduleChipLabel(cls);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.borderLight,
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A112F1C),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: const Color(0xFF17381D).withValues(alpha: 0.06),
          highlightColor: const Color(0xFF17381D).withValues(alpha: 0.03),
          onTap: () => _showClassDetailsDialog(cls),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // ─── 1. TOP HEADER ROW: Class time badge + 3-dots popup menu ───
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFA7F3D0),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.access_time_rounded,
                              size: 11,
                              color: Color(0xFF047857),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                scheduleChipText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF047857),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          size: 19,
                          color: Color(0xFF64748B),
                        ),
                        onSelected: (val) {
                          if (val == 'view') _showClassDetailsDialog(cls);
                          if (val == 'edit') _showCreateClassDialog(cls);
                          if (val == 'delete') _confirmDelete(cls);
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'view',
                            child: Row(
                              children: [
                                const Icon(Icons.visibility_outlined, size: 18, color: Color(0xFF047857)),
                                const SizedBox(width: 8),
                                Text(
                                  'View Details',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF334155)),
                                const SizedBox(width: 8),
                                Text(
                                  'Edit Class',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                const Icon(Icons.delete_outline_rounded, color: AppTheme.danger, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'Delete Class',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.danger,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // ─── 2. MIDDLE CONTENT ROW: Subject icon + title & batch & teacher ───
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFA7F3D0).withValues(alpha: 0.8),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          _getSubjectIcon(cls.subject, cls.className),
                          size: 19,
                          color: const Color(0xFF17381D),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            cls.className.isNotEmpty ? cls.className : cls.subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _getBatchSubtitle(cls),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 12,
                                color: Color(0xFF047857),
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  cls.teacherName.isNotEmpty ? cls.teacherName : 'Unassigned',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF047857),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // ─── 3. BOTTOM SECTION: Linear attendance progress & schedule days ───
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Attendance',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                        Text(
                          '${(progress * 100).round()}%',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        height: 5,
                        child: LinearProgressIndicator(
                          value: progress,
                          backgroundColor: const Color(0xFFE2E8F0),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF17381D),
                          ),
                        ),
                      ),
                    ),
                    if (cls.dayDisplay.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 10.5,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              cls.dayDisplay,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);
    final attendanceProv = Provider.of<AttendanceProvider>(context);

    final filteredClasses = academic.classes.where((c) {
      final matchesQuery = _searchQuery.isEmpty ||
          c.className.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          c.subject.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          c.teacherName.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesTeacher = _filterTeacherId == null || c.teacherId == _filterTeacherId;
      final matchesBatch = _filterBatchId == null || c.batchId == _filterBatchId;

      return matchesQuery && matchesTeacher && matchesBatch;
    }).toList()
      ..sort(ClassModel.compareByStartTime);

    final isMobile = MediaQuery.of(context).size.width < 700;

    final content = SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
                // Top Toolbar: Search, Filters & Schedule Button
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(isMobile ? 14 : 16),
                    child: isMobile
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CustomTextField(
                                controller: _searchController,
                                label: '',
                                hint: 'Search classes...',
                                prefixIcon: Icons.search_rounded,
                                onChanged: (val) => setState(() => _searchQuery = val),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 12,
                                runSpacing: 8,
                                alignment: WrapAlignment.spaceBetween,
                                children: [
                                  if (academic.teachers.isNotEmpty)
                                    ConstrainedBox(
                                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width - 72),
                                      child: DropdownButton<String?>(
                                        value: _filterTeacherId,
                                        isExpanded: true,
                                        hint: Text('All Teachers', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
                                        underline: const SizedBox(),
                                        items: [
                                          DropdownMenuItem<String?>(
                                            value: null,
                                            child: Text('All Teachers', maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                                          ),
                                          ...academic.teachers.map((t) => DropdownMenuItem<String?>(
                                                value: t.teacherId,
                                                child: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 13)),
                                              )),
                                        ],
                                        onChanged: (val) => setState(() => _filterTeacherId = val),
                                      ),
                                    ),
                                  if (academic.batches.isNotEmpty)
                                    ConstrainedBox(
                                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width - 72),
                                      child: DropdownButton<String?>(
                                        value: _filterBatchId,
                                        isExpanded: true,
                                        hint: Text('All Batches', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
                                        underline: const SizedBox(),
                                        items: [
                                          DropdownMenuItem<String?>(
                                            value: null,
                                            child: Text('All Batches', maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                                          ),
                                          ...academic.batches.map((b) => DropdownMenuItem<String?>(
                                                value: b.batchId,
                                                child: Text('${b.batchName} (${b.batchNumber})', maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 13)),
                                              )),
                                        ],
                                        onChanged: (val) => setState(() => _filterBatchId = val),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: () => _showCreateClassDialog(),
                                icon: const Icon(Icons.add_rounded, size: 20),
                                label: const Text('Schedule Class'),
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                ),
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              // Search Bar
                              Expanded(
                                flex: 3,
                                child: CustomTextField(
                                  controller: _searchController,
                                  label: '',
                                  hint: 'Search by class title, subject, or teacher...',
                                  prefixIcon: Icons.search_rounded,
                                  onChanged: (val) => setState(() => _searchQuery = val),
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Teacher Filter
                              if (academic.teachers.isNotEmpty) ...[
                                DropdownButton<String?>(
                                  value: _filterTeacherId,
                                  hint: Text('All Teachers', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
                                  underline: const SizedBox(),
                                  items: [
                                    DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text('All Teachers', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                                    ),
                                    ...academic.teachers.map((t) => DropdownMenuItem<String?>(
                                          value: t.teacherId,
                                          child: Text(t.name, style: GoogleFonts.inter(fontSize: 13)),
                                        )),
                                  ],
                                  onChanged: (val) => setState(() => _filterTeacherId = val),
                                ),
                                const SizedBox(width: 12),
                              ],

                              // Batch Filter
                              if (academic.batches.isNotEmpty) ...[
                                DropdownButton<String?>(
                                  value: _filterBatchId,
                                  hint: Text('All Batches', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
                                  underline: const SizedBox(),
                                  items: [
                                    DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text('All Batches', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                                    ),
                                    ...academic.batches.map((b) => DropdownMenuItem<String?>(
                                          value: b.batchId,
                                          child: Text('${b.batchName} (${b.batchNumber})', style: GoogleFonts.inter(fontSize: 13)),
                                        )),
                                  ],
                                  onChanged: (val) => setState(() => _filterBatchId = val),
                                ),
                                const SizedBox(width: 16),
                              ],

                              // Add Class Button
                              ElevatedButton.icon(
                                onPressed: () => _showCreateClassDialog(),
                                icon: const Icon(Icons.add_rounded, size: 20),
                                label: const Text('Schedule Class'),
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 20),

                // Class Cards Grid
                filteredClasses.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: const BoxDecoration(
                                  color: AppTheme.primaryTint,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.schedule_rounded, size: 48, color: AppTheme.primary),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No Classes Scheduled Yet',
                                style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Click "Schedule Class" to assign a teacher, set class time, and choose a batch.',
                                style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: () => _showCreateClassDialog(),
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('Schedule First Class'),
                              ),
                            ],
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth;
                            // Responsive 2-column grid layout like in teacher portal
                            final int crossAxisCount = width < 380 ? 1 : (width > 1100 ? 3 : 2);
                            final double childAspectRatio = width < 380
                                ? 1.55
                                : (width < 500
                                    ? 0.96
                                    : (width < 800
                                        ? 1.15
                                        : (crossAxisCount == 3 ? 1.18 : 1.45)));

                            return GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 24),
                              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                childAspectRatio: childAspectRatio,
                              ),
                              itemCount: filteredClasses.length,
                              itemBuilder: (context, index) {
                                return _buildAdminClassCard(
                                  context: context,
                                  cls: filteredClasses[index],
                                  index: index,
                                  attendanceProv: attendanceProv,
                                );
                              },
                            );
                          },
                        ),
              ],
            ),
          );

    if (widget.embedded) return content;

    return AdminShellScreen(
      title: 'Class Management',
      activeRoute: AppRoutes.adminClasses,
      child: content,
    );
  }
}
