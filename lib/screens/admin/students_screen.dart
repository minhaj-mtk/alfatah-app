import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'admin_shell_screen.dart';
import 'student_detail_screen.dart';
import '../../providers/academic_provider.dart';
import '../../models/student_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/student_avatar.dart';
import '../../services/cloudinary_service.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';
import 'package:intl/intl.dart';

class StudentsScreen extends StatefulWidget {
  final bool embedded;
  const StudentsScreen({super.key, this.embedded = false});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedBatchFilter;
  bool _isActionLoading = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openStudentDetail(StudentModel st, {int initialTabIndex = 0}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudentDetailScreen(
          student: st,
          studentId: st.studentId,
          batchId: st.batchId,
          initialTabIndex: initialTabIndex,
        ),
        settings: RouteSettings(
          name: AppRoutes.studentDetail,
          arguments: st,
        ),
      ),
    );
  }

  void _showAddStudentDialog([StudentModel? student]) {
    final formKey = GlobalKey<FormState>();
    final academic = Provider.of<AcademicProvider>(context, listen: false);
    final nameCtrl = TextEditingController(text: student?.name ?? '');
    final rollCtrl = TextEditingController(text: student?.rollNumber ?? '');
    DateTime? selectedDob = student?.dob;
    final dobCtrl = TextEditingController(
      text: student?.dob != null ? DateFormat('dd/MM/yyyy').format(student!.dob!) : '',
    );
    final placeCtrl = TextEditingController(text: student?.place ?? '');
    final phoneCtrl = TextEditingController(text: student?.phone ?? '');
    final emailCtrl = TextEditingController(text: student?.email ?? '');
    String? selectedBatchId = student?.batchId ?? (academic.batches.isNotEmpty ? academic.batches.first.batchId : null);
    final isEditing = student != null;
    bool isSaving = false;
    bool isUploadingPhoto = false;
    Uint8List? pickedPhotoBytes;
    String? pickedPhotoName;
    String currentPhotoUrl = student?.photoUrl ?? '';
    final cloudinaryService = CloudinaryService();
    String registerPreview = isEditing ? student.registerNumber : '';

    if (academic.batches.isEmpty) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text('No Batches Found', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
          content: const Text(
            'You need to create at least one Batch before adding students.\n\nPlease go to Batches Management first.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushReplacementNamed(context, AppRoutes.adminBatches);
              },
              child: const Text('Go to Batches'),
            ),
          ],
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            if (!isEditing && registerPreview.isEmpty) {
              academic.getNextRegisterNumber().then((val) {
                if (context.mounted) {
                  setDialogState(() => registerPreview = val);
                }
              });
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      isEditing ? Icons.edit_note_rounded : Icons.person_add_alt_1_rounded,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isEditing ? 'Edit Student Details' : 'Add Student to Firestore',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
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
                        Text(
                          isEditing
                              ? 'Update student profile information in Firestore.'
                              : 'Enter student details below. Register numbers are strictly auto-generated.',
                          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                        ),
                        const SizedBox(height: 16),

                        // Circular Image Picker Preview Widget
                        Center(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Stack(
                                children: [
                                  InkWell(
                                    onTap: isSaving
                                        ? null
                                        : () async {
                                            try {
                                              final picked = await cloudinaryService.pickImage();
                                              if (picked != null) {
                                                setDialogState(() {
                                                  pickedPhotoBytes = picked.bytes;
                                                  pickedPhotoName = picked.fileName;
                                                });
                                              }
                                            } catch (e) {
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text('Failed to pick image: $e'),
                                                    backgroundColor: AppTheme.danger,
                                                  ),
                                                );
                                              }
                                            }
                                          },
                                    borderRadius: BorderRadius.circular(52),
                                    child: Container(
                                      width: 96,
                                      height: 96,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppTheme.primaryTint,
                                        border: Border.all(
                                          color: AppTheme.primary.withValues(alpha: 0.35),
                                          width: 2.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppTheme.primary.withValues(alpha: 0.1),
                                            blurRadius: 12,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: ClipOval(
                                        child: pickedPhotoBytes != null
                                            ? Image.memory(
                                                pickedPhotoBytes!,
                                                width: 96,
                                                height: 96,
                                                fit: BoxFit.cover,
                                              )
                                            : (currentPhotoUrl.isNotEmpty
                                                ? StudentAvatar(
                                                    photoUrl: currentPhotoUrl,
                                                    name: nameCtrl.text,
                                                    radius: 48,
                                                  )
                                                : const Icon(
                                                    Icons.person_rounded,
                                                    size: 52,
                                                    color: AppTheme.primary,
                                                  )),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: InkWell(
                                      onTap: isSaving
                                          ? null
                                          : () async {
                                              try {
                                                final picked = await cloudinaryService.pickImage();
                                                if (picked != null) {
                                                  setDialogState(() {
                                                    pickedPhotoBytes = picked.bytes;
                                                    pickedPhotoName = picked.fileName;
                                                  });
                                                }
                                              } catch (e) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(
                                                      content: Text('Failed to pick image: $e'),
                                                      backgroundColor: AppTheme.danger,
                                                    ),
                                                  );
                                                }
                                              }
                                            },
                                      child: Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primary,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 2.5),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.15),
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.camera_alt_rounded,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        pickedPhotoBytes != null
                                            ? (pickedPhotoName != null ? 'Selected: $pickedPhotoName' : 'New photo selected')
                                            : (currentPhotoUrl.isNotEmpty
                                                ? 'Tap avatar to change photo'
                                                : 'Tap to upload photo (Cloudinary)'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: pickedPhotoBytes != null ? AppTheme.primary : AppTheme.textSecondary,
                                        ),
                                      ),
                                    ),
                                    if (pickedPhotoBytes != null || (isEditing && currentPhotoUrl.isNotEmpty)) ...[
                                      const SizedBox(width: 8),
                                      InkWell(
                                        onTap: isSaving
                                            ? null
                                            : () {
                                                setDialogState(() {
                                                  pickedPhotoBytes = null;
                                                  pickedPhotoName = null;
                                                  currentPhotoUrl = '';
                                                });
                                              },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppTheme.danger.withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'Remove',
                                            style: GoogleFonts.inter(
                                              fontSize: 11,
                                              color: AppTheme.danger,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Register Number: Non-editable auto-generated unique identifier
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.lock_outline_rounded, size: 18, color: AppTheme.textMuted),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Register Number (Auto-generated • Unique)',
                                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textMuted),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isEditing
                                          ? (student.registerNumber.isNotEmpty ? student.registerNumber : 'Assigned on save')
                                          : (registerPreview.isNotEmpty ? '$registerPreview (Auto-assigned)' : 'Auto-generated on save'),
                                      style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.primary),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryTint,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text('LOCKED', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Full Name
                        CustomTextField(
                          controller: nameCtrl,
                          label: 'Full Name *',
                          hint: 'e.g. Muhammad Ali',
                          prefixIcon: Icons.person_outline_rounded,
                          validator: (val) => val == null || val.trim().isEmpty ? 'Full name is required' : null,
                        ),
                        const SizedBox(height: 14),

                        // Date of Birth (DOB) - Mandatory
                        InkWell(
                          onTap: isSaving
                              ? null
                              : () async {
                                  final now = DateTime.now();
                                  final initial = selectedDob ?? DateTime(now.year - 18, 1, 1);
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: initial.isAfter(now) ? now : initial,
                                    firstDate: DateTime(1960),
                                    lastDate: now,
                                    helpText: 'Select Date of Birth (DOB)',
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
                                    setDialogState(() {
                                      selectedDob = picked;
                                      dobCtrl.text = DateFormat('dd/MM/yyyy').format(picked);
                                    });
                                  }
                                },
                          child: IgnorePointer(
                            child: CustomTextField(
                              controller: dobCtrl,
                              label: 'Date of Birth (DOB) *',
                              hint: 'DD/MM/YYYY (Tap to select)',
                              prefixIcon: Icons.calendar_today_rounded,
                              validator: (val) {
                                if (selectedDob == null || val == null || val.trim().isEmpty) {
                                  return 'Date of birth is mandatory';
                                }
                                return null;
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Batch Select Dropdown
                        Text(
                          'Assigned Batch *',
                          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: selectedBatchId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppTheme.borderLight)),
                            prefixIcon: const Icon(Icons.school_outlined, color: AppTheme.primary),
                          ),
                          dropdownColor: Colors.white,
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
                          onChanged: isSaving ? null : (val) => setDialogState(() => selectedBatchId = val),
                          validator: (val) => val == null ? 'Please select a batch' : null,
                        ),
                        const SizedBox(height: 14),

                        // Roll Number with Per-Batch Uniqueness Validation
                        CustomTextField(
                          controller: rollCtrl,
                          label: 'Roll Number (Unique in Batch) *',
                          hint: 'e.g. 01, 101, or CS-01',
                          prefixIcon: Icons.badge_outlined,
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Roll number is required';
                            final trimmed = val.trim().toLowerCase();
                            final duplicate = academic.students.any((s) =>
                                s.batchId == selectedBatchId &&
                                s.rollNumber.trim().toLowerCase() == trimmed &&
                                (!isEditing || s.studentId != student.studentId));
                            if (duplicate) {
                              return 'Roll number already assigned in this batch';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // Place / City
                        CustomTextField(
                          controller: placeCtrl,
                          label: 'Place / City (Optional)',
                          hint: 'e.g. Kozhikode, Malappuram',
                          prefixIcon: Icons.location_on_outlined,
                        ),
                        const SizedBox(height: 14),

                        // Phone Number
                        CustomTextField(
                          controller: phoneCtrl,
                          label: 'Phone Number (Optional)',
                          hint: 'e.g. +91 98765 43210',
                          prefixIcon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 14),

                        // Email Address
                        CustomTextField(
                          controller: emailCtrl,
                          label: 'Email Address (Optional)',
                          hint: 'student@alfatah.edu',
                          prefixIcon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(context),
                  child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          final selectedBatch = academic.batches.firstWhere((b) => b.batchId == selectedBatchId);

                          setDialogState(() {
                            isSaving = true;
                            isUploadingPhoto = pickedPhotoBytes != null;
                          });

                          String finalPhotoUrl = currentPhotoUrl;

                          // 1. Upload new photo to Cloudinary if picked
                          if (pickedPhotoBytes != null) {
                            try {
                              finalPhotoUrl = await cloudinaryService.uploadImageBytes(
                                bytes: pickedPhotoBytes!,
                                fileName: pickedPhotoName ?? 'student_${DateTime.now().millisecondsSinceEpoch}.jpg',
                              );
                            } catch (uploadErr) {
                              if (context.mounted) {
                                setDialogState(() {
                                  isSaving = false;
                                  isUploadingPhoto = false;
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Failed to upload photo to Cloudinary: $uploadErr'),
                                    backgroundColor: AppTheme.danger,
                                  ),
                                );
                              }
                              return;
                            }
                          }

                          setDialogState(() => isUploadingPhoto = false);

                          bool success = false;
                          if (isEditing) {
                            final updated = student.copyWith(
                              name: nameCtrl.text.trim(),
                              rollNumber: rollCtrl.text.trim(),
                              batchId: selectedBatch.batchId,
                              batchName: '${selectedBatch.batchName} (${selectedBatch.batchNumber})',
                              place: placeCtrl.text.trim(),
                              phone: phoneCtrl.text.trim(),
                              email: emailCtrl.text.trim(),
                              dob: selectedDob,
                              photoUrl: finalPhotoUrl,
                            );
                            success = await academic.updateStudent(updated);
                          } else {
                            success = await academic.createStudent(
                              name: nameCtrl.text.trim(),
                              rollNumber: rollCtrl.text.trim(),
                              batchId: selectedBatch.batchId,
                              batchName: '${selectedBatch.batchName} (${selectedBatch.batchNumber})',
                              place: placeCtrl.text.trim(),
                              phone: phoneCtrl.text.trim(),
                              email: emailCtrl.text.trim(),
                              dob: selectedDob,
                              photoUrl: finalPhotoUrl,
                            );
                          }

                          if (!mounted) return;
                          setDialogState(() => isSaving = false);

                          if (success) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isEditing
                                      ? 'Student "${nameCtrl.text.trim()}" updated in Firestore!'
                                      : 'Student "${nameCtrl.text.trim()}" added to Firestore successfully!',
                                ),
                                backgroundColor: AppTheme.success,
                              ),
                            );
                          } else if (academic.errorMessage != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(academic.errorMessage!),
                                backgroundColor: AppTheme.danger,
                              ),
                            );
                          }
                        },
                  child: isSaving
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            ),
                            const SizedBox(width: 8),
                            Text(isUploadingPhoto ? 'Uploading Photo...' : 'Saving...'),
                          ],
                        )
                      : Text(isEditing ? 'Save Changes' : 'Add to Firestore'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmDeleteStudent(StudentModel student) {
    final academic = Provider.of<AcademicProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        backgroundColor: Colors.white,
        title: Row(
          children: [
            const Icon(Icons.delete_forever_rounded, color: AppTheme.danger, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Delete Student?',
                style: GoogleFonts.outfit(fontSize: 19, fontWeight: FontWeight.bold, color: AppTheme.danger),
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to delete student "${student.name}" (Roll: ${student.rollNumber}) from Firestore?\n\nThis action cannot be undone.',
          style: GoogleFonts.inter(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              setState(() => _isActionLoading = true);
              final ok = await academic.deleteStudent(student.studentId);
              setState(() => _isActionLoading = false);

              if (mounted) {
                if (ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Student "${student.name}" deleted from Firestore.'),
                      backgroundColor: AppTheme.warning,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Delete failed: ${academic.errorMessage}'),
                      backgroundColor: AppTheme.danger,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Student'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteDemoStudents() {
    final academic = Provider.of<AcademicProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        backgroundColor: Colors.white,
        title: Row(
          children: [
            const Icon(Icons.cleaning_services_rounded, color: AppTheme.warning, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Delete Demo Students?',
                style: GoogleFonts.outfit(fontSize: 19, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
              ),
            ),
          ],
        ),
        content: const Text(
          'This will remove all seeded demo students from the Firestore database.\n\nStudents you created manually will remain safe.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              setState(() => _isActionLoading = true);
              final count = await academic.deleteDemoStudents();
              setState(() => _isActionLoading = false);

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('$count demo student(s) deleted from Firestore.'),
                    backgroundColor: AppTheme.success,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.warning,
              foregroundColor: Colors.black,
            ),
            child: const Text('Clear Demo Students'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAllStudents() {
    final academic = Provider.of<AcademicProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        backgroundColor: Colors.white,
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppTheme.danger, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Delete ALL Students?',
                style: GoogleFonts.outfit(fontSize: 19, fontWeight: FontWeight.bold, color: AppTheme.danger),
              ),
            ),
          ],
        ),
        content: const Text(
          'WARNING: This will permanently delete ALL student documents currently in Firestore.\n\nAre you sure you want to proceed?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              setState(() => _isActionLoading = true);
              final count = await academic.deleteAllStudents();
              setState(() => _isActionLoading = false);

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('All $count student documents deleted from Firestore.'),
                    backgroundColor: AppTheme.danger,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Everything'),
          ),
        ],
      ),
    );
  }

  /// Agentic helper function to standardize inconsistent batch names into clean labels (e.g. "Class 8", "Class 7", "Class 9")
  String _standardizeBatchName(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';

    final text = raw.trim();
    final lower = text.toLowerCase();

    // 1. Ordinal word mapping (e.g., "seventh" -> "Class 7", "eighth" -> "Class 8")
    const wordOrdinals = {
      'first': '1',
      'second': '2',
      'third': '3',
      'fourth': '4',
      'fifth': '5',
      'sixth': '6',
      'seventh': '7',
      'eighth': '8',
      'ninth': '9',
      'tenth': '10',
      'eleventh': '11',
      'twelfth': '12',
    };

    for (final entry in wordOrdinals.entries) {
      if (RegExp(r'\b' + entry.key + r'\b', caseSensitive: false).hasMatch(lower)) {
        return 'Class ${entry.value}';
      }
    }

    // 2. Numbers with ordinal suffixes or spaced suffixes: "8 th", "8th", "9 th bach (3@2026)"
    final ordinalNumberMatch = RegExp(r'\b([1-9]|1[0-2])\s*(?:st|nd|rd|th)\b', caseSensitive: false).firstMatch(lower);
    if (ordinalNumberMatch != null) {
      return 'Class ${ordinalNumberMatch.group(1)}';
    }

    // 3. Explicit keywords: "class 8", "grade 7", "batch 9", "std 10", "standard 6"
    final keywordMatch = RegExp(r'\b(?:class|grade|std|standard|batch)\s*([1-9]|1[0-2])\b', caseSensitive: false).firstMatch(lower);
    if (keywordMatch != null) {
      return 'Class ${keywordMatch.group(1)}';
    }

    // 4. Standalone class number: e.g. "8", " 9 "
    final standaloneMatch = RegExp(r'^\s*([1-9]|1[0-2])\s*$').firstMatch(lower);
    if (standaloneMatch != null) {
      return 'Class ${standaloneMatch.group(1)}';
    }

    // 5. University / Degree programs like "BS Computer Science (CS-2024-A)"
    return text.replaceAll(RegExp(r'\s+'), ' ');
  }

  Widget _buildMobileStudentList(List<StudentModel> students, AcademicProvider academic) {
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: students.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final st = students[index];
        final isDemo = st.studentId.startsWith('std_') || st.email.contains('@student.al-fatah.edu');

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StudentAvatar(
                      photoUrl: st.photoUrl,
                      name: st.name,
                      radius: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  st.name,
                                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (st.registerNumber.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEDE9FE),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: const Color(0xFFDDD6FE)),
                                  ),
                                  child: Text(
                                    st.registerNumber,
                                    style: GoogleFonts.outfit(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF6D28D9),
                                    ),
                                  ),
                                ),
                              ],
                              if (isDemo) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'DEMO',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFD97706),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Roll No: ${st.rollNumber} • ${_standardizeBatchName(st.batchName)}',
                            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (st.place.trim().isNotEmpty || st.phone.trim().isNotEmpty || st.email.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (st.place.trim().isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_on_outlined, size: 13, color: AppTheme.textMuted),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                st.place,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      if (st.phone.trim().isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.phone_outlined, size: 13, color: AppTheme.textMuted),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                st.phone,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      if (st.email.trim().isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.email_outlined, size: 13, color: AppTheme.textMuted),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                st.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
                const Divider(color: AppTheme.borderLight, height: 18),
                Row(
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.account_box_outlined, size: 16, color: AppTheme.primary),
                      label: const Text('Profile', style: TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600)),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _openStudentDetail(st),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.assignment_turned_in_outlined, size: 15, color: Color(0xFF1D4314)),
                      label: const Text('Sulook', style: TextStyle(fontSize: 12, color: Color(0xFF1D4314), fontWeight: FontWeight.w600)),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _openStudentDetail(st, initialTabIndex: 1),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, color: AppTheme.primary, size: 18),
                      tooltip: 'Edit Student',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _showAddStudentDialog(st),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.danger, size: 18),
                      tooltip: 'Delete Student',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _confirmDeleteStudent(st),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);

    final query = _searchQuery.trim().toLowerCase();
    final filteredStudents = academic.students.where((st) {
      final matchesQuery = query.isEmpty ||
          st.name.toLowerCase().contains(query) ||
          st.rollNumber.toLowerCase().contains(query) ||
          st.registerNumber.toLowerCase().contains(query);
      final matchesBatch = _selectedBatchFilter == null || st.batchId == _selectedBatchFilter;
      return matchesQuery && matchesBatch;
    }).toList()
      ..sort(
        StudentModel.rosterComparator(batchFilterId: _selectedBatchFilter),
      );

    final isMobile = MediaQuery.of(context).size.width < 700;

    final content = Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Bar
            if (isMobile) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.primaryTint,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_done_rounded, color: AppTheme.primary, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      'Firestore Live: ${academic.students.length} Students',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (academic.students.any((s) => s.studentId.startsWith('std_') || s.email.contains('@student.al-fatah.edu')))
                    OutlinedButton.icon(
                      onPressed: _isActionLoading ? null : _confirmDeleteDemoStudents,
                      icon: const Icon(Icons.cleaning_services_rounded, size: 16, color: AppTheme.warning),
                      label: const Text('Delete Demo', style: TextStyle(color: AppTheme.warning)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppTheme.warning),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  if (academic.students.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: _isActionLoading ? null : _confirmDeleteAllStudents,
                      icon: const Icon(Icons.delete_sweep_rounded, size: 16, color: AppTheme.danger),
                      label: const Text('Delete All', style: TextStyle(color: AppTheme.danger)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppTheme.danger),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: () => _showAddStudentDialog(),
                    icon: const Icon(Icons.person_add_rounded),
                    label: const Text('Add Student'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ],
              ),
            ] else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryTint,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.cloud_done_rounded, color: AppTheme.primary, size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Firestore Live: ${academic.students.length} Students',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    children: [
                      if (academic.students.any((s) => s.studentId.startsWith('std_') || s.email.contains('@student.al-fatah.edu')))
                        OutlinedButton.icon(
                          onPressed: _isActionLoading ? null : _confirmDeleteDemoStudents,
                          icon: const Icon(Icons.cleaning_services_rounded, size: 16, color: AppTheme.warning),
                          label: const Text('Delete Demo Students', style: TextStyle(color: AppTheme.warning)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppTheme.warning),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      if (academic.students.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: _isActionLoading ? null : _confirmDeleteAllStudents,
                          icon: const Icon(Icons.delete_sweep_rounded, size: 16, color: AppTheme.danger),
                          label: const Text('Delete All', style: TextStyle(color: AppTheme.danger)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppTheme.danger),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ElevatedButton.icon(
                        onPressed: () => _showAddStudentDialog(),
                        icon: const Icon(Icons.person_add_rounded),
                        label: const Text('Add Student to Firestore'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            const SizedBox(height: 16),

            // Search & Filter Bar
            if (isMobile) ...[
              TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val),
                style: GoogleFonts.inter(color: AppTheme.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search student...',
                  hintStyle: GoogleFonts.inter(color: AppTheme.textMuted),
                  prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primary),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppTheme.borderLight)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    value: _selectedBatchFilter,
                    isExpanded: true,
                    hint: Text('All Batches', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
                    dropdownColor: Colors.white,
                    icon: const Icon(Icons.filter_alt_outlined, color: AppTheme.primary),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All Batches (${academic.students.length})', style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
                      ),
                      ...academic.batches.map((b) {
                        return DropdownMenuItem<String?>(
                          value: b.batchId,
                          child: Text('${b.batchName} (${b.batchNumber})', style: GoogleFonts.inter(color: AppTheme.textPrimary)),
                        );
                      }),
                    ],
                    onChanged: (val) => setState(() => _selectedBatchFilter = val),
                  ),
                ),
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: GoogleFonts.inter(color: AppTheme.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Search student by name or roll number...',
                        hintStyle: GoogleFonts.inter(color: AppTheme.textMuted),
                        prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primary),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppTheme.borderLight)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Batch Filter Dropdown
                  Expanded(
                    flex: 2,
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          value: _selectedBatchFilter,
                          hint: Text('All Batches', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
                          dropdownColor: Colors.white,
                          icon: const Icon(Icons.filter_alt_outlined, color: AppTheme.primary),
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text('All Batches (${academic.students.length})', style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
                            ),
                            ...academic.batches.map((b) {
                              return DropdownMenuItem<String?>(
                                value: b.batchId,
                                child: Text('${b.batchName} (${b.batchNumber})', style: GoogleFonts.inter(color: AppTheme.textPrimary)),
                              );
                            }),
                          ],
                          onChanged: (val) => setState(() => _selectedBatchFilter = val),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 16),

            // Error Banner
            if (academic.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppTheme.danger),
                    const SizedBox(width: 10),
                    Expanded(child: Text(academic.errorMessage!, style: GoogleFonts.inter(color: AppTheme.danger))),
                    IconButton(icon: const Icon(Icons.close, color: AppTheme.danger), onPressed: () => academic.clearError()),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Students Table Card (Refactored Clean Modern SaaS Table)
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: academic.isLoading || _isActionLoading
                    ? const Center(child: SpinKitThreeBounce(color: AppTheme.primary, size: 28))
                    : filteredStudents.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.school_outlined, size: 48, color: AppTheme.textMuted.withValues(alpha: 0.5)),
                                const SizedBox(height: 12),
                                Text(
                                  academic.students.isEmpty
                                      ? 'No students found in Firestore.\nClick "+ Add Student to Firestore" to enroll students.'
                                      : 'No students match your search filter.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 14),
                                ),
                                if (academic.students.isEmpty) ...[
                                  const SizedBox(height: 16),
                                  ElevatedButton.icon(
                                    onPressed: () => _showAddStudentDialog(),
                                    icon: const Icon(Icons.add_rounded),
                                    label: const Text('Add First Student'),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : isMobile
                            ? _buildMobileStudentList(filteredStudents, academic)
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  return SingleChildScrollView(
                                    scrollDirection: Axis.vertical,
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: ConstrainedBox(
                                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                                    child: DataTable(
                                      border: TableBorder(
                                        horizontalInside: BorderSide(color: Colors.grey.shade200, width: 1),
                                        bottom: BorderSide(color: Colors.grey.shade200, width: 1),
                                      ),
                                      dividerThickness: 0,
                                      horizontalMargin: 24,
                                      columnSpacing: 28,
                                      headingRowHeight: 46,
                                      dataRowMinHeight: 60,
                                      dataRowMaxHeight: 60,
                                      headingRowColor: WidgetStateProperty.all(const Color(0xFFF9FAFB)),
                                      columns: [
                                        DataColumn(
                                          label: Text(
                                            'REG NO',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'ROLL NO',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'STUDENT NAME',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'BATCH PROGRAM',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'PLACE',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'PHONE',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'EMAIL',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'ACTIONS',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                      rows: filteredStudents.map((st) {
                                        final isDemo = st.studentId.startsWith('std_') || st.email.contains('@student.al-fatah.edu');

                                        return DataRow(
                                          color: WidgetStateProperty.resolveWith<Color?>((states) {
                                            if (states.contains(WidgetState.hovered)) {
                                              return const Color(0xFFF9FAFB);
                                            }
                                            return Colors.white;
                                          }),
                                          cells: [
                                            // 1. Reg No: Auto-generated unique register number pill
                                            DataCell(
                                              st.registerNumber.isNotEmpty
                                                  ? Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: AppTheme.primaryTint,
                                                        borderRadius: BorderRadius.circular(6),
                                                        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                                                      ),
                                                      child: Text(
                                                        st.registerNumber,
                                                        style: GoogleFonts.outfit(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.bold,
                                                          color: AppTheme.primary,
                                                        ),
                                                      ),
                                                    )
                                                  : Text(
                                                      '—',
                                                      style: TextStyle(
                                                        color: Colors.grey.shade400,
                                                        fontSize: 13,
                                                      ),
                                                    ),
                                            ),
                                            // 2. Roll No: Minimalist pill badge with soft grey background and dark text
                                            DataCell(
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.grey.shade100,
                                                  borderRadius: BorderRadius.circular(20),
                                                  border: Border.all(color: Colors.grey.shade300, width: 1),
                                                ),
                                                child: Text(
                                                  st.rollNumber,
                                                  style: TextStyle(
                                                    color: Colors.grey.shade800,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            // 3. Student Name
                                            DataCell(
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  StudentAvatar(
                                                    photoUrl: st.photoUrl,
                                                    name: st.name,
                                                    radius: 17,
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Text(
                                                    st.name,
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.w600,
                                                      color: Color(0xFF0F172A),
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                  if (isDemo) ...[
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFFFEF3C7),
                                                        borderRadius: BorderRadius.circular(4),
                                                      ),
                                                      child: const Text(
                                                        'DEMO',
                                                        style: TextStyle(
                                                          fontSize: 9,
                                                          fontWeight: FontWeight.bold,
                                                          color: Color(0xFFD97706),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            // 4. Batch Program: Standardized using agentic helper function
                                            DataCell(
                                              Text(
                                                _standardizeBatchName(st.batchName),
                                                style: TextStyle(
                                                  color: Colors.grey.shade700,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            // 5. Place
                                            DataCell(
                                              st.place.trim().isNotEmpty
                                                  ? Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        const Icon(Icons.location_on_outlined, size: 13, color: AppTheme.textMuted),
                                                        const SizedBox(width: 4),
                                                        Text(
                                                          st.place,
                                                          style: TextStyle(
                                                            color: Colors.grey.shade700,
                                                            fontSize: 13,
                                                          ),
                                                        ),
                                                      ],
                                                    )
                                                  : Text(
                                                      '—',
                                                      style: TextStyle(
                                                        color: Colors.grey.shade400,
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.w400,
                                                      ),
                                                    ),
                                            ),
                                            // 6. Phone: Light grey placeholder '—' for missing entries
                                            DataCell(
                                              st.phone.trim().isNotEmpty
                                                  ? Text(
                                                      st.phone,
                                                      style: TextStyle(
                                                        color: Colors.grey.shade700,
                                                        fontSize: 13,
                                                      ),
                                                    )
                                                  : Text(
                                                      '—',
                                                      style: TextStyle(
                                                        color: Colors.grey.shade400,
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.w400,
                                                      ),
                                                    ),
                                            ),
                                            // 7. Email: Light grey placeholder '—' for missing entries
                                            DataCell(
                                              st.email.trim().isNotEmpty
                                                  ? Text(
                                                      st.email,
                                                      style: TextStyle(
                                                        color: Colors.grey.shade700,
                                                        fontSize: 13,
                                                      ),
                                                    )
                                                  : Text(
                                                      '—',
                                                      style: TextStyle(
                                                        color: Colors.grey.shade400,
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.w400,
                                                      ),
                                                    ),
                                            ),
                                            // 8. Actions: Profile, edit & delete icons
                                            DataCell(
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  IconButton(
                                                    icon: const Icon(Icons.account_box_outlined, color: AppTheme.primary, size: 18),
                                                    tooltip: 'View Profile & Qualifications',
                                                    splashRadius: 18,
                                                    onPressed: () => _openStudentDetail(st),
                                                  ),
                                                  const SizedBox(width: 2),
                                                  IconButton(
                                                    icon: const Icon(Icons.assignment_turned_in_outlined, color: Color(0xFF1D4314), size: 18),
                                                    tooltip: 'Activity & Sulook Report',
                                                    splashRadius: 18,
                                                    onPressed: () => _openStudentDetail(st, initialTabIndex: 1),
                                                  ),
                                                  const SizedBox(width: 2),
                                                  IconButton(
                                                    icon: Icon(Icons.edit_outlined, color: Colors.grey.shade600, size: 18),
                                                    tooltip: 'Edit Student',
                                                    splashRadius: 18,
                                                    onPressed: () => _showAddStudentDialog(st),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  IconButton(
                                                    icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade400, size: 18),
                                                    tooltip: 'Delete Student from Firestore',
                                                    splashRadius: 18,
                                                    onPressed: () => _confirmDeleteStudent(st),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      );

    if (widget.embedded) return content;

    return AdminShellScreen(
      title: 'Student Roster',
      activeRoute: AppRoutes.adminStudents,
      child: content,
    );
  }
}
