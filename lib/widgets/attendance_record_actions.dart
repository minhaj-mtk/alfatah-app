import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';
import '../models/attendance_model.dart';
import '../services/firestore_service.dart';

class AttendanceStatusStyle {
  final Color bg;
  final Color fg;
  final String label;

  const AttendanceStatusStyle({
    required this.bg,
    required this.fg,
    required this.label,
  });
}

/// Shared UI helpers for rendering status badges, editing, and deleting
/// attendance records consistently across Admin & Teacher consoles.
class AttendanceRecordActions {
  AttendanceRecordActions._();

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  static AttendanceStatusStyle styleForStatus(String rawStatus) {
    switch (rawStatus.trim().toLowerCase()) {
      case 'present':
        return const AttendanceStatusStyle(
          bg: Color(0xFFD1FAE5),
          fg: Color(0xFF065F46),
          label: 'PRESENT',
        );
      case 'late':
        return const AttendanceStatusStyle(
          bg: Color(0xFFFEF3C7),
          fg: Color(0xFF92400E),
          label: 'LATE',
        );
      case 'medical':
        return const AttendanceStatusStyle(
          bg: Color(0xFFE0F2FE),
          fg: Color(0xFF0369A1),
          label: 'MEDICAL',
        );
      case 'absent':
      default:
        return const AttendanceStatusStyle(
          bg: Color(0xFFFEE2E2),
          fg: Color(0xFFB91C1C),
          label: 'ABSENT',
        );
    }
  }

  static Widget buildStatusBadge(String rawStatus, {bool compact = false}) {
    final s = styleForStatus(rawStatus);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: s.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: s.fg.withValues(alpha: 0.35)),
      ),
      child: Text(
        s.label,
        style: GoogleFonts.inter(
          fontSize: compact ? 10.5 : 11,
          fontWeight: FontWeight.bold,
          color: s.fg,
        ),
      ),
    );
  }

  /// Opens an Edit Attendance dialog/bottom sheet allowing Admin or Teacher to
  /// update status (`Present`, `Absent`, `Late`, `Medical`), Date, and Remarks.
  /// Returns `true` if updated successfully in Firestore.
  static Future<bool> showEditDialog(
    BuildContext context,
    AttendanceModel record,
  ) async {
    String selectedStatus = record.status.trim().toLowerCase();
    if (!const ['present', 'absent', 'late', 'medical']
        .contains(selectedStatus)) {
      selectedStatus = 'absent';
    }
    DateTime selectedDate =
        DateTime.tryParse(record.date) ?? record.markedAt;
    final remarksCtrl = TextEditingController(text: record.remarks);
    bool isSaving = false;
    bool didUpdate = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> pickDate() async {
              final picked = await showDatePicker(
                context: ctx,
                initialDate: selectedDate,
                firstDate: DateTime(2024),
                lastDate: DateTime.now().add(const Duration(days: 365)),
                builder: (dCtx, child) => Theme(
                  data: Theme.of(dCtx).copyWith(
                    colorScheme: const ColorScheme.light(
                      primary: _forestGreen,
                      onPrimary: Colors.white,
                    ),
                  ),
                  child: child!,
                ),
              );
              if (picked == null) return;
              setSheetState(() => selectedDate = picked);
            }

            Future<void> save() async {
              setSheetState(() => isSaving = true);
              try {
                final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
                final updatedMarkedAt = DateTime(
                  selectedDate.year,
                  selectedDate.month,
                  selectedDate.day,
                  record.markedAt.hour,
                  record.markedAt.minute,
                );
                final updated = record.copyWith(
                  date: dateStr,
                  status: selectedStatus,
                  remarks: remarksCtrl.text.trim(),
                  markedAt: updatedMarkedAt,
                );
                await FirestoreService().updateAttendanceRecord(record, updated);
                didUpdate = true;
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Updated attendance for ${record.studentName} (${selectedStatus.toUpperCase()}).',
                      ),
                      backgroundColor: _forestGreen,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              } catch (e) {
                if (sheetCtx.mounted) {
                  setSheetState(() => isSaving = false);
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Could not update attendance: $e'),
                      backgroundColor: AppTheme.danger,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              }
            }

            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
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
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _emeraldMint,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.edit_calendar_rounded,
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
                                      'Edit Attendance Record',
                                      style: GoogleFonts.outfit(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${record.rollNumber.isNotEmpty ? '#${record.rollNumber} • ' : ''}${record.studentName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: isSaving
                                    ? null
                                    : () => Navigator.pop(sheetCtx),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          Text(
                            'ATTENDANCE STATUS',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textSecondary,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: const [
                              ('present', 'Present'),
                              ('absent', 'Absent'),
                              ('late', 'Late'),
                              ('medical', 'Medical'),
                            ].map((entry) {
                              final key = entry.$1;
                              final label = entry.$2;
                              final active = selectedStatus == key;
                              final s = styleForStatus(key);
                              return ChoiceChip(
                                label: Text(label),
                                selected: active,
                                selectedColor: s.bg,
                                labelStyle: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active ? s.fg : AppTheme.textSecondary,
                                ),
                                side: BorderSide(
                                  color: active
                                      ? s.fg
                                      : AppTheme.borderLight,
                                ),
                                onSelected: (_) => setSheetState(
                                  () => selectedStatus = key,
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),

                          InkWell(
                            onTap: pickDate,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppTheme.borderLight),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today_rounded,
                                    size: 17,
                                    color: _forestGreen,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'ATTENDANCE DATE',
                                          style: GoogleFonts.inter(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textMuted,
                                          ),
                                        ),
                                        Text(
                                          DateFormat('EEE, dd MMM yyyy')
                                              .format(selectedDate),
                                          style: GoogleFonts.inter(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.edit_outlined,
                                    size: 17,
                                    color: _forestGreen,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          TextField(
                            controller: remarksCtrl,
                            maxLines: 2,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              labelText: 'Remarks (Optional)',
                              hintText:
                                  'e.g., Late arrival reason, medical note...',
                              prefixIcon: const Icon(
                                Icons.notes_rounded,
                                color: _forestGreen,
                                size: 20,
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          ElevatedButton.icon(
                            onPressed: isSaving ? null : save,
                            icon: isSaving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.check_rounded, size: 18),
                            label: Text(
                              'Save Changes',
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
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    remarksCtrl.dispose();
    return didUpdate;
  }

  /// Shows confirmation dialog and deletes the attendance record from Firestore.
  /// Returns `true` if deleted.
  static Future<bool> confirmAndDelete(
    BuildContext context,
    AttendanceModel record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete Attendance Record?',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Delete this attendance record for ${record.studentName} on ${record.date.isNotEmpty ? record.date : DateFormat('dd MMM yyyy').format(record.markedAt)}?',
          style: GoogleFonts.inter(
            fontSize: 13.5,
            color: AppTheme.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return false;
    try {
      await FirestoreService().deleteAttendanceRecord(record);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Deleted attendance record for ${record.studentName}.',
            ),
            backgroundColor: _forestGreen,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not delete attendance record: $e'),
            backgroundColor: AppTheme.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    }
  }

  /// Red-outlined bulk delete action button (`Delete All` or
  /// `Delete Filtered (X)`), automatically disabled when [count] is 0.
  static Widget buildBulkDeleteButton({
    required int count,
    required bool isFiltered,
    required VoidCallback? onPressed,
  }) {
    final enabled = count > 0 && onPressed != null;
    final label = isFiltered ? 'Delete Filtered ($count)' : 'Delete All';

    return OutlinedButton.icon(
      onPressed: enabled ? onPressed : null,
      icon: Icon(
        Icons.delete_outline_rounded,
        size: 17,
        color: enabled ? AppTheme.danger : AppTheme.textMuted,
      ),
      label: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: enabled ? AppTheme.danger : AppTheme.textMuted,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTheme.danger,
        disabledForegroundColor: AppTheme.textMuted,
        backgroundColor: Colors.white,
        side: BorderSide(
          color: enabled
              ? AppTheme.danger.withValues(alpha: 0.55)
              : AppTheme.borderLight,
          width: 1.2,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  /// Shows a warning confirmation dialog showing the exact record count and
  /// permanently deletes all [records] via chunked Firestore `WriteBatch` ops.
  /// Returns `true` if deleted.
  static Future<bool> confirmAndBulkDelete(
    BuildContext context,
    List<AttendanceModel> records, {
    String? filterSummary,
  }) async {
    if (records.isEmpty) return false;
    final count = records.length;
    final unit = count == 1 ? 'record' : 'records';
    final titleUnit = count == 1 ? 'Record' : 'Records';
    bool didDelete = false;
    bool isDeleting = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> runDelete() async {
              setDialogState(() => isDeleting = true);
              try {
                final deletedCount =
                    await FirestoreService().deleteAttendanceRecordsBulk(records);
                didDelete = true;
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                if (context.mounted) {
                  final dUnit = deletedCount == 1 ? 'record' : 'records';
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Deleted $deletedCount attendance $dUnit',
                      ),
                      backgroundColor: _forestGreen,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              } catch (e) {
                if (dialogCtx.mounted) {
                  setDialogState(() => isDeleting = false);
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Could not delete attendance records: $e',
                      ),
                      backgroundColor: AppTheme.danger,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              }
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: AppTheme.danger,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Delete $count Attendance $titleUnit?',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 17.5,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Are you sure you want to permanently delete all $count displayed attendance $unit? This action cannot be undone.',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      height: 1.45,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  if (filterSummary != null &&
                      filterSummary.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Text(
                        'Target: ${filterSummary.trim()}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed:
                      isDeleting ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  onPressed: isDeleting ? null : runDelete,
                  icon: isDeleting
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.delete_forever_rounded, size: 17),
                  label: Text(
                    isDeleting ? 'Deleting...' : 'Delete $count $titleUnit',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.danger,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    return didDelete;
  }
}
