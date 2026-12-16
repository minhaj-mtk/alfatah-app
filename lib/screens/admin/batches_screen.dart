import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'admin_shell_screen.dart';
import '../../providers/academic_provider.dart';
import '../../models/batch_model.dart';
import '../../models/student_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';

class BatchesScreen extends StatefulWidget {
  const BatchesScreen({Key? key}) : super(key: key);

  @override
  State<BatchesScreen> createState() => _BatchesScreenState();
}

class _BatchesScreenState extends State<BatchesScreen> {
  void _showAddBatchDialog([BatchModel? batch]) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: batch?.batchName ?? '');
    final numCtrl = TextEditingController(text: batch?.batchNumber ?? '');
    final courseCtrl = TextEditingController(text: batch?.courseName ?? '');
    final isEditing = batch != null;

    showDialog(
      context: context,
      builder: (context) {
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
                child: Icon(
                  isEditing ? Icons.edit_rounded : Icons.add_rounded,
                  color: AppTheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isEditing ? 'Edit Batch' : 'Create New Batch',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: ResponsiveUtils.dialogWidth(context, maxWidth: 450),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomTextField(
                      controller: nameCtrl,
                      label: 'Batch Name *',
                      hint: 'e.g. 8 th',
                      validator: (val) => val == null || val.trim().isEmpty ? 'Batch Name required' : null,
                    ),
                    const SizedBox(height: 14),
                    CustomTextField(
                      controller: numCtrl,
                      label: 'Batch Number *',
                      hint: 'e.g. 8',
                      validator: (val) => val == null || val.trim().isEmpty ? 'Batch Number required' : null,
                    ),
                    const SizedBox(height: 14),
                    CustomTextField(
                      controller: courseCtrl,
                      label: 'Course *',
                      hint: 'e.g. HS',
                      validator: (val) => val == null || val.trim().isEmpty ? 'Course required' : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final academic = Provider.of<AcademicProvider>(context, listen: false);
                bool success = false;
                if (isEditing) {
                  final updated = batch.copyWith(
                    batchName: nameCtrl.text.trim(),
                    batchNumber: numCtrl.text.trim(),
                    courseName: courseCtrl.text.trim(),
                  );
                  success = await academic.updateBatch(updated);
                  if (mounted && success) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Batch updated successfully.'),
                        backgroundColor: AppTheme.success,
                      ),
                    );
                  }
                } else {
                  success = await academic.createBatch(
                    batchName: nameCtrl.text.trim(),
                    batchNumber: numCtrl.text.trim(),
                    courseName: courseCtrl.text.trim(),
                  );
                  if (mounted && success) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Batch created successfully.'),
                        backgroundColor: AppTheme.success,
                      ),
                    );
                  }
                }
              },
              child: Text(isEditing ? 'Save Changes' : 'Create Batch'),
            ),
          ],
        );
      },
    );
  }

  void _confirmDeleteBatch(BatchModel batch) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Delete Batch',
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.danger),
          ),
          content: Text(
            'Are you sure you want to delete batch "${batch.batchName}" (${batch.batchNumber})?\n\nThis will remove the batch document from Firestore.',
            style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
              onPressed: () async {
                Navigator.pop(context);
                final ok = await Provider.of<AcademicProvider>(context, listen: false).deleteBatch(batch.batchId);
                if (ok && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Batch deleted successfully.'),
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

  void _showEnrolledStudentsModal(BatchModel batch) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Consumer<AcademicProvider>(
          builder: (context, academic, _) {
            final batchStudents = academic.students
                .where((s) => s.batchId == batch.batchId)
                .toList()
              ..sort(StudentModel.compareByRollNumber);
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  batch.batchName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                ),
                                Text(
                                  'Batch Code: ${batch.batchNumber} • Course: ${batch.courseName}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: AppTheme.textPrimary),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                      const Divider(color: AppTheme.borderLight, height: 24),
                      Text(
                        'Enrolled Students (${batchStudents.length})',
                        style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: batchStudents.isEmpty
                            ? Center(child: Text('No students enrolled in this batch yet.', style: GoogleFonts.inter(color: AppTheme.textMuted)))
                            : ListView.separated(
                                itemCount: batchStudents.length,
                                separatorBuilder: (_, __) => const Divider(color: AppTheme.borderLight),
                                itemBuilder: (context, index) {
                                  final st = batchStudents[index];
                                  return ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: AppTheme.primaryTint,
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(st.rollNumber, style: GoogleFonts.outfit(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.bold)),
                                        ),
                                      ),
                                    ),
                                    title: Text(st.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.w600)),
                                    subtitle: Text('Roll No: ${st.rollNumber}', style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 12)),
                                  );
                                },
                              ),
                      ),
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

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);

    final isMobile = MediaQuery.of(context).size.width < 650;

    return AdminShellScreen(
      title: 'Academic Batches',
      activeRoute: AppRoutes.adminBatches,
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Academic Batches (${academic.batches.length})',
                    style: GoogleFonts.outfit(fontSize: isMobile ? 18 : 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _showAddBatchDialog(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Batch'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: academic.batches.isEmpty
                  ? Center(child: Text('No batches created yet.', style: GoogleFonts.inter(color: AppTheme.textMuted)))
                  : isMobile
                      ? ListView.separated(
                          padding: const EdgeInsets.only(bottom: 24),
                          itemCount: academic.batches.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final batch = academic.batches[index];
                            final studentCount =
                                academic.students.where((s) => s.batchId == batch.batchId).length;
                            return _buildCompactBatchCard(batch, studentCount);
                          },
                        )
                      : GridView.builder(
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 420,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                            mainAxisExtent: 146,
                          ),
                          itemCount: academic.batches.length,
                          itemBuilder: (context, index) {
                            final batch = academic.batches[index];
                            final studentCount =
                                academic.students.where((s) => s.batchId == batch.batchId).length;
                            return _buildCompactBatchCard(batch, studentCount);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactBatchCard(BatchModel batch, int studentCount) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => _showEnrolledStudentsModal(batch),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─── TOP ROW: ICON + TITLE/COURSE + BATCH CODE PILL ──────────
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.school_rounded,
                        color: Color(0xFF1D4314),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            batch.batchName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Course: ${batch.courseName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F8E9),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFDCEDC8)),
                        ),
                        child: Text(
                          batch.batchNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF33691E),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const Divider(
                  height: 20,
                  thickness: 1,
                  color: Color(0xFFF1F5F9),
                ),

                // ─── BOTTOM ACTION ROW: STUDENT COUNT + EDIT/DELETE ──────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.people_alt_outlined,
                            size: 16,
                            color: Color(0xFF1D4314),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '$studentCount Students',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF334155),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Tooltip(
                          message: 'Edit',
                          child: InkWell(
                            onTap: () => _showAddBatchDialog(batch),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F8E9),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.edit_outlined,
                                size: 17,
                                color: Color(0xFF33691E),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'Delete',
                          child: InkWell(
                            onTap: () => _confirmDeleteBatch(batch),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.delete_outline_rounded,
                                size: 17,
                                color: AppTheme.danger,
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
        ),
      ),
    );
  }
}
