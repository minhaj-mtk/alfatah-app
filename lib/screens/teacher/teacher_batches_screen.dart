import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'widgets/teacher_glass_bottom_nav_bar.dart';
import '../../providers/academic_provider.dart';
import '../../models/batch_model.dart';
import '../../models/student_model.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';

class AcademicBatchesScreen extends StatefulWidget {
  final bool embedded;
  const AcademicBatchesScreen({Key? key, this.embedded = false}) : super(key: key);

  @override
  State<AcademicBatchesScreen> createState() => _AcademicBatchesScreenState();
}

typedef TeacherBatchesScreen = AcademicBatchesScreen;

class _AcademicBatchesScreenState extends State<AcademicBatchesScreen> {
  void _showEnrolledStudentsModal(BatchModel batch) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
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
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.75,
                child: Padding(
                  padding: const EdgeInsets.all(24),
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
                            ? Center(child: Text('No students enrolled in this batch.', style: GoogleFonts.inter(color: AppTheme.textMuted)))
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
                                          child: Text(
                                            st.rollNumber.isNotEmpty ? st.rollNumber : '-',
                                            maxLines: 1,
                                            style: GoogleFonts.outfit(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ),
                                    ),
                                    title: Text(st.name, style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.w600)),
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
    final allBatches = academic.batches;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 650;
    final isNarrow = screenWidth < 380;

    final Widget content = Padding(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'All Registered Batches (${allBatches.length}):',
            style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: allBatches.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.class_outlined, size: 48, color: AppTheme.textMuted),
                        const SizedBox(height: 12),
                        Text('No batches registered yet.', style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 15)),
                      ],
                    ),
                  )
                : GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: isNarrow ? 1 : (isMobile ? 2 : (screenWidth >= 1000 ? 3 : 2)),
                      crossAxisSpacing: isNarrow ? 12 : 16,
                      mainAxisSpacing: 14,
                      childAspectRatio: isNarrow ? 2.1 : (isMobile ? 1.05 : 1.3),
                    ),
                    itemCount: allBatches.length,
                    itemBuilder: (context, index) {
                      final batch = allBatches[index];
                      final studentCount = academic.students.where((s) => s.batchId == batch.batchId).length;

                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: AppTheme.borderLight),
                        ),
                        child: InkWell(
                          onTap: () => _showEnrolledStudentsModal(batch),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryTint,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                                  ),
                                  child: Text(
                                    batch.batchNumber.isNotEmpty ? batch.batchNumber : 'Batch',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  batch.batchName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Course: ${batch.courseName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                ),
                                const Spacer(),
                                Row(
                                  children: [
                                    const Icon(Icons.people_outline_rounded, size: 14, color: AppTheme.primary),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        '$studentCount Enrolled Students',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.primary),
                                      ),
                                    ),
                                  ],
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
      ),
    );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F2),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textPrimary),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          'Academic Batches',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        bottom: false,
        child: content,
      ),
      bottomNavigationBar: TeacherGlassBottomNavBar(
        currentIndex: -1,
        onTap: (index) {
          switch (index) {
            case 0:
              Navigator.pushReplacementNamed(context, AppRoutes.teacherDashboard);
              break;
            case 1:
              Navigator.pushReplacementNamed(context, AppRoutes.teacherClasses);
              break;
            case 2:
              Navigator.pushReplacementNamed(context, AppRoutes.teacherMarks);
              break;
            case 3:
              Navigator.pushReplacementNamed(context, AppRoutes.teacherStudents);
              break;
          }
        },
      ),
    );
  }
}
