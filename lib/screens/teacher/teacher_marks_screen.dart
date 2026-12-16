import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'teacher_shell_screen.dart';
import '../admin/admin_shell_screen.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';
import '../../providers/auth_provider.dart';
import '../../providers/academic_provider.dart';
import '../../providers/mark_provider.dart';
import '../../models/class_model.dart';
import '../../models/student_model.dart';
import '../../widgets/grade_badge.dart';
import '../../widgets/student_avatar.dart';
import '../../services/marks_pdf_service.dart';
import '../../widgets/marks_pdf_export_sheet.dart';

class TeacherMarksScreen extends StatefulWidget {
  final ClassModel? initialClass;
  final bool embedded;
  final bool isAdminMode;
  final String? backButtonLabel;

  const TeacherMarksScreen({
    super.key,
    this.initialClass,
    this.embedded = false,
    this.isAdminMode = false,
    this.backButtonLabel,
  });

  @override
  State<TeacherMarksScreen> createState() => _TeacherMarksScreenState();
}

class _TeacherMarksScreenState extends State<TeacherMarksScreen> {
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _studentSearchController = TextEditingController();
  String _studentSearchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initSession();
    });
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _studentSearchController.dispose();
    super.dispose();
  }

  bool _isAdminContext(AuthProvider auth) {
    return widget.isAdminMode || (auth.currentUser?.isAdmin ?? false);
  }

  void _openBatchMarksPdf(BuildContext context, MarkProvider markProv) {
    final batchLabel = markProv.selectedClass?.batchName.isNotEmpty == true
        ? markProv.selectedClass!.batchName
        : (markProv.selectedBatch?.batchName.isNotEmpty == true
            ? markProv.selectedBatch!.batchName
            : (markProv.selectedClass?.className ?? 'Selected Batch'));

    final rawExam = markProv.examName.trim().isNotEmpty
        ? markProv.examName.trim()
        : (markProv.examNameController.text.trim().isNotEmpty
            ? markProv.examNameController.text.trim()
            : markProv.selectedExamType);

    if (markProv.isExternalExam) {
      final rows = MarksPdfService.fromExternalBatchEntries(
        markProv.batchMarksheetEntries,
        examName: rawExam,
        examDate: markProv.examDate,
      );
      MarksPdfExportSheet.showBatchSheet(
        context,
        examCategoryLabel: 'External / Board',
        examName: rawExam,
        subjectName: 'Multiple Subjects',
        batchName: batchLabel,
        examDate: markProv.examDate,
        maxMarksLabel: markProv.batchSubjectsTotalMax.toStringAsFixed(0),
        rows: rows,
      );
      return;
    }

    final rawSubject = markProv.selectedSubject.trim().isNotEmpty
        ? markProv.selectedSubject.trim()
        : (markProv.selectedClass?.subject.trim().isNotEmpty == true
            ? markProv.selectedClass!.subject.trim()
            : 'All Subjects');

    final rows = MarksPdfService.fromBatchEntries(
      markProv.markEntries,
      subject: rawSubject,
      examName: rawExam,
      examDate: markProv.examDate,
    );

    MarksPdfExportSheet.showBatchSheet(
      context,
      examCategoryLabel: 'Internal / Institutional',
      examName: rawExam,
      subjectName: rawSubject,
      batchName: batchLabel,
      examDate: markProv.examDate,
      maxMarksLabel: markProv.globalMaxMarks.toStringAsFixed(0),
      rows: rows,
    );
  }

  Widget _buildSingleStudentPdfButton(
    BuildContext context,
    StudentModel student,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        onPressed: () => MarksPdfExportSheet.showSingleStudentSheet(
          context,
          student: student,
          examLabel: 'Mark_Card',
        ),
        icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
        label: const Text('Download / Print Marks PDF'),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF1D4314),
          backgroundColor: const Color(0xFFE8F5E9).withValues(alpha: 0.45),
          side: BorderSide(
            color: const Color(0xFF1D4314).withValues(alpha: 0.4),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  List<ClassModel> _resolveVisibleClasses(AuthProvider auth, AcademicProvider academic) {
    final user = auth.currentUser;
    final isAdmin = _isAdminContext(auth);
    final userLower = user?.name.toLowerCase().trim() ?? '';
    final userUsername = (user?.username ?? '').toLowerCase().trim();
    final matchedTeacher = academic.teachers.where((t) {
      return t.authUid == user?.uid ||
          t.teacherId == user?.uid ||
          (userUsername.isNotEmpty && t.username.toLowerCase() == userUsername) ||
          (userLower.isNotEmpty && t.name.toLowerCase().trim() == userLower) ||
          (user?.email != null && t.email.toLowerCase() == user!.email.toLowerCase());
    }).toList();
    final teacherProfile = matchedTeacher.isNotEmpty ? matchedTeacher.first : null;

    return ClassModel.classesForUser(
      allClasses: academic.classes,
      isAdmin: isAdmin,
      userUid: user?.uid,
      userName: user?.name,
      teacherProfileId: teacherProfile?.teacherId,
      teacherProfileAuthUid: teacherProfile?.authUid,
      teacherProfileName: teacherProfile?.name,
    );
  }

  void _initSession() {
    final academic = Provider.of<AcademicProvider>(context, listen: false);
    final markProv = Provider.of<MarkProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);

    // If teacher has an initialClass or class list, select the initial or first class
    ClassModel? targetClass = widget.initialClass;
    if (targetClass == null) {
      final currentTeacherClasses = _resolveVisibleClasses(auth, academic);

      if (currentTeacherClasses.isNotEmpty) {
        targetClass = currentTeacherClasses.first;
      }
    }

    if (targetClass != null && markProv.selectedClass?.classId != targetClass.classId) {
      markProv.setSelectedClass(targetClass, academic.students);
      if (targetClass.subject.isNotEmpty) {
        _subjectController.text = targetClass.subject;
        markProv.setSelectedSubject(targetClass.subject, academic.students);
      }
    } else if (markProv.selectedSubject.isNotEmpty) {
      _subjectController.text = markProv.selectedSubject;
    } else if (targetClass != null && targetClass.subject.isNotEmpty) {
      _subjectController.text = targetClass.subject;
      markProv.setSelectedSubject(targetClass.subject, academic.students);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final academic = Provider.of<AcademicProvider>(context);
    final markProv = Provider.of<MarkProvider>(context);
    final isAdmin = _isAdminContext(auth);

    // Classes assigned to current teacher (or all for admin)
    final myClasses = _resolveVisibleClasses(auth, academic);

    final content = LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = ResponsiveUtils.isMobile(constraints.maxWidth);
          final padding = ResponsiveUtils.pagePadding(constraints.maxWidth);

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              padding,
              padding,
              padding,
              isMobile ? padding + 96 : padding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with Title and Mode Selector
                _buildHeaderAndModeSelector(context, markProv, isMobile),
                const SizedBox(height: 20),

                // Form Configuration Controls Card (Exam Name, Subject, Date, Max Marks)
                _buildConfigurationCard(context, markProv, academic, isMobile),
                const SizedBox(height: 20),

                // Alert Banners (Success & Error feedback)
                if (markProv.sessionErrorMessage != null)
                  _buildFeedbackBanner(
                    message: markProv.sessionErrorMessage!,
                    isError: true,
                  ),
                if (markProv.sessionSuccessMessage != null)
                  _buildFeedbackBanner(
                    message: markProv.sessionSuccessMessage!,
                    isError: false,
                  ),

                // Dynamic Mode View
                if (markProv.entryMode == MarkEntryMode.batch)
                  _buildBatchWiseMode(context, markProv, academic, myClasses, auth, isMobile)
                else
                  _buildSingleStudentMode(context, markProv, academic, auth, isMobile),
              ],
            ),
          );
        },
      );

    if (widget.embedded && widget.initialClass == null) return content;

    if (isAdmin) {
      return AdminShellScreen(
        title: 'Enter Student Marks',
        activeRoute: AppRoutes.adminMarks,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: AppTheme.borderLight),
                ),
              ),
              child: Row(
                children: [
                  InkWell(
                    onTap: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      } else {
                        Navigator.pushReplacementNamed(context, AppRoutes.adminMarks);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.arrow_back_rounded, size: 16, color: AppTheme.primary),
                          const SizedBox(width: 6),
                          Text(
                            widget.backButtonLabel ?? 'Back to Marks Audit',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: content),
          ],
        ),
      );
    }

    return TeacherShellScreen(
      initialIndex: 2,
      title: 'Student Marks',
      activeRoute: AppRoutes.teacherMarks,
      child: content,
    );
  }

  // ==================== HEADER & MODE SELECTOR ====================
  Widget _buildHeaderAndModeSelector(BuildContext context, MarkProvider markProv, bool isMobile) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Student Mark List',
                    style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose whether to record marks for an entire batch or for a single student.',
                    style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  _buildSegmentedButtons(markProv, isFullWidth: true),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Student Mark List',
                          style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Enter, evaluate, and synchronize assessment records with Firebase Firestore.',
                          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  _buildSegmentedButtons(markProv, isFullWidth: false),
                ],
              ),
      ),
    );
  }

  Widget _buildSegmentedButtons(MarkProvider markProv, {required bool isFullWidth}) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
        children: [
          _buildModeTab(
            title: 'By Batch',
            icon: Icons.groups_rounded,
            isSelected: markProv.entryMode == MarkEntryMode.batch,
            onTap: () => markProv.setEntryMode(MarkEntryMode.batch),
            isFullWidth: isFullWidth,
          ),
          const SizedBox(width: 4),
          _buildModeTab(
            title: 'Single Student',
            icon: Icons.person_rounded,
            isSelected: markProv.entryMode == MarkEntryMode.single,
            onTap: () => markProv.setEntryMode(MarkEntryMode.single),
            isFullWidth: isFullWidth,
          ),
        ],
      ),
    );
  }

  Widget _buildModeTab({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isFullWidth,
  }) {
    final tab = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: isFullWidth ? 8 : 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? AppTheme.primary : AppTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? AppTheme.primary : AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return isFullWidth ? Expanded(child: tab) : tab;
  }

  // ==================== CONFIGURATION CONTROLS CARD ====================
  Widget _buildConfigurationCard(
    BuildContext context,
    MarkProvider markProv,
    AcademicProvider academic,
    bool isMobile,
  ) {
    final dateFormat = DateFormat('dd MMM yyyy');

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.settings_suggest_rounded, color: AppTheme.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Examination & Subject Settings',
                        style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                      Text(
                        'Specify the exam, subject, assessment date, and maximum possible score.',
                        style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: AppTheme.borderLight, height: 1),
            const SizedBox(height: 18),

            // Examination Category Switcher (Internal vs External)
            _buildCategorySelector(markProv, isMobile),
            const SizedBox(height: 16),

            // Optional Board / Institution Name & Passing Year when External is active
            if (markProv.isExternalExam) ...[
              _buildExternalMetadataFields(markProv, isMobile),
              const SizedBox(height: 16),
            ],

            // Responsive Form Row
            if (isMobile) ...[
              _buildExamSelector(markProv, academic),
              if (!markProv.isExternalExam) ...[
                const SizedBox(height: 14),
                _buildSubjectField(markProv, academic),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _buildDatePicker(context, markProv, dateFormat)),
                  if (!markProv.isExternalExam) ...[
                    const SizedBox(width: 12),
                    Expanded(child: _buildMaxMarksField(markProv)),
                  ],
                ],
              ),
            ] else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _buildExamSelector(markProv, academic)),
                  if (!markProv.isExternalExam) ...[
                    const SizedBox(width: 14),
                    Expanded(flex: 3, child: _buildSubjectField(markProv, academic)),
                  ],
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: _buildDatePicker(context, markProv, dateFormat)),
                  if (!markProv.isExternalExam) ...[
                    const SizedBox(width: 14),
                    Expanded(flex: 2, child: _buildMaxMarksField(markProv)),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==================== CATEGORY & EXTERNAL METADATA ====================
  Widget _buildCategorySelector(MarkProvider markProv, bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'EXAMINATION CATEGORY',
          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.6),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            _buildCategoryPill(
              title: 'Internal / Institutional',
              subtitle: 'Regular school assessments',
              icon: Icons.school_rounded,
              isSelected: !markProv.isExternalExam,
              onTap: () => markProv.setExamCategory('internal'),
            ),
            _buildCategoryPill(
              title: 'External / Board / Previous Academic',
              subtitle: 'SSLC, Plus Two, Entrance, Transfer Marks',
              icon: Icons.workspace_premium_rounded,
              isSelected: markProv.isExternalExam,
              onTap: () => markProv.setExamCategory('external'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCategoryPill({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryTint : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppTheme.primary : AppTheme.borderLight,
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.1),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? AppTheme.primary : AppTheme.textSecondary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? AppTheme.primary : AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      color: isSelected ? AppTheme.primary.withValues(alpha: 0.8) : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExternalMetadataFields(MarkProvider markProv, bool isMobile) {
    final boardField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'BOARD / INSTITUTION NAME',
          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.6),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: markProv.boardNameController,
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
          decoration: const InputDecoration(
            isDense: true,
            hintText: 'e.g. Kerala State Board, CBSE, ICSE',
            prefixIcon: Icon(Icons.account_balance_rounded, color: AppTheme.primary, size: 18),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
        ),
      ],
    );

    final yearField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'YEAR OF PASSING',
          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.6),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: markProv.yearOfPassingController,
          keyboardType: TextInputType.number,
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
          decoration: const InputDecoration(
            isDense: true,
            hintText: 'e.g. 2024',
            prefixIcon: Icon(Icons.calendar_today_rounded, color: AppTheme.primary, size: 18),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        children: [
          boardField,
          const SizedBox(height: 12),
          yearField,
        ],
      );
    }

    return Row(
      children: [
        Expanded(flex: 3, child: boardField),
        const SizedBox(width: 14),
        Expanded(flex: 2, child: yearField),
      ],
    );
  }

  // ==================== FREE-TEXT / AUTOCOMPLETE EXAM SELECTOR ====================
  Widget _buildExamSelector(MarkProvider markProv, AcademicProvider academic) {
    final List<String> suggestions = markProv.isExternalExam
        ? const [
            'SSLC Board Exam',
            'Plus Two Board Exam (Class 12)',
            'CBSE Class 10 Board Exam',
            'CBSE Class 12 Board Exam',
            'ICSE Class 10 Board Exam',
            'ISC Class 12 Board Exam',
            'State Entrance Exam (KEAM / Engineering)',
            'NEET Entrance Exam',
            'Previous Academic School Transfer Assessment',
          ]
        : const [
            'Unit Test 1',
            'Unit Test 2',
            'Mid-Term Exam',
            'Quarterly Exam',
            'Half-Yearly Exam',
            'Annual / Final Exam',
            'Class Assessment Test',
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              'EXAMINATION NAME',
              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.6),
            ),
            Text(
              'Free Text / Type freely',
              style: GoogleFonts.inter(fontSize: 10, color: AppTheme.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Autocomplete<String>(
          initialValue: TextEditingValue(text: markProv.examName),
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return suggestions;
            }
            return suggestions.where((String option) {
              return option.toLowerCase().contains(textEditingValue.text.toLowerCase());
            });
          },
          onSelected: (String selection) {
            markProv.setExamName(selection, academic.students);
          },
          fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
            if (controller.text != markProv.examName && !focusNode.hasFocus) {
              controller.text = markProv.examName;
            }

            return TextField(
              controller: controller,
              focusNode: focusNode,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
              decoration: InputDecoration(
                isDense: true,
                hintText: markProv.isExternalExam ? 'e.g. SSLC Board Exam 2026' : 'e.g. Mid-Term / Unit Test',
                prefixIcon: const Icon(Icons.edit_calendar_rounded, color: AppTheme.primary, size: 18),
                suffixIcon: controller.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 16, color: AppTheme.textSecondary),
                        onPressed: () {
                          controller.clear();
                          markProv.onExamNameChanged('', academic.students);
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
              onChanged: (val) {
                markProv.onExamNameChanged(val, academic.students);
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildSubjectField(MarkProvider markProv, AcademicProvider academic) {
    final existingSubjects = academic.classes
        .map((c) => c.subject.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    if (existingSubjects.isEmpty) {
      existingSubjects.addAll(['Fiqh', 'Hadith', 'Tafsir', 'Tajweed', 'Arabic', 'Quran']);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SUBJECT',
          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.6),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _subjectController,
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'e.g. Fiqh / Arabic',
            prefixIcon: const Icon(Icons.menu_book_rounded, color: AppTheme.primary, size: 18),
            suffixIcon: PopupMenuButton<String>(
              icon: const Icon(Icons.arrow_drop_down_rounded, color: AppTheme.textSecondary),
              tooltip: 'Choose standard subject',
              onSelected: (val) {
                _subjectController.text = val;
                markProv.setSelectedSubject(val, academic.students);
              },
              itemBuilder: (context) {
                return existingSubjects.map((s) {
                  return PopupMenuItem<String>(
                    value: s,
                    child: Text(s, style: GoogleFonts.inter(fontSize: 13)),
                  );
                }).toList();
              },
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
          onChanged: (val) {
            markProv.setSelectedSubject(val.trim(), academic.students);
          },
        ),
      ],
    );
  }

  Widget _buildDatePicker(BuildContext context, MarkProvider markProv, DateFormat dateFormat) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'EXAM DATE',
          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.6),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: markProv.examDate,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
            );
            if (picked != null) {
              markProv.setExamDate(picked);
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 16, color: AppTheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dateFormat.format(markProv.examDate),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMaxMarksField(MarkProvider markProv) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'MAX MARKS',
          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.6),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: markProv.globalMaxController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            isDense: true,
            hintText: '100',
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            suffixIcon: IconButton(
              icon: const Icon(Icons.done_all_rounded, size: 18, color: AppTheme.primary),
              tooltip: 'Apply max marks to all rows',
              onPressed: () {
                final val = double.tryParse(markProv.globalMaxController.text);
                if (val != null && val > 0) {
                  markProv.updateGlobalMaxMarks(val);
                }
              },
            ),
          ),
          onSubmitted: (val) {
            final parsed = double.tryParse(val);
            if (parsed != null && parsed > 0) {
              markProv.updateGlobalMaxMarks(parsed);
            }
          },
        ),
      ],
    );
  }

  // ==================== MODE A: BATCH-WISE ENTRY VIEW ====================
  Widget _buildBatchWiseMode(
    BuildContext context,
    MarkProvider markProv,
    AcademicProvider academic,
    List<ClassModel> myClasses,
    AuthProvider auth,
    bool isMobile,
  ) {
    final hasSelection = markProv.selectedClass != null || markProv.selectedBatch != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Batch / Class Dropdown Selector Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.class_rounded, color: AppTheme.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Select Batch / Class',
                            style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                          ),
                          Text(
                            'Choose an active batch to load and manage student scores.',
                            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildBatchOrClassDropdown(markProv, academic, myClasses),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Content: Loader, Prompt, or Student Mark List
        if (markProv.isLoadingClassMarks)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(60.0),
              child: SpinKitFadingCircle(color: AppTheme.primary, size: 40),
            ),
          )
        else if (!hasSelection)
          _buildEmptyPrompt('Please select a batch or class above to view and enter marks.')
        else if (markProv.isExternalExam)
          if (markProv.batchMarksheetEntries.isEmpty)
            _buildEmptyPrompt('No active students found in this batch for external marksheet.')
          else
            _buildBatchMultiSubjectSection(
              context,
              markProv,
              academic,
              auth.currentUser?.name ?? (_isAdminContext(auth) ? 'Administrator' : 'Teacher'),
              isMobile,
            )
        else if (markProv.markEntries.isEmpty)
          _buildEmptyPrompt('No active students found in this batch.')
        else ...[
          // Summary & Batch Save Action Bar
          _buildBatchActionBar(
            context,
            markProv,
            auth.currentUser?.name ?? (_isAdminContext(auth) ? 'Administrator' : 'Teacher'),
            isMobile,
          ),
          const SizedBox(height: 16),

          // Step-by-Step Roll-Number-Wise Animated Wizard Card
          _BatchMarksStepWizardCard(
            markProv: markProv,
            updaterName:
                auth.currentUser?.name ?? (_isAdminContext(auth) ? 'Administrator' : 'Teacher'),
            isMobile: isMobile,
            onSaveAll: () => _saveAllBatchMarks(
              context,
              markProv,
              auth.currentUser?.name ?? (_isAdminContext(auth) ? 'Administrator' : 'Teacher'),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _saveAllBatchMarks(
    BuildContext context,
    MarkProvider markProv,
    String updaterName,
  ) async {
    final ok = await markProv.saveBatchMarks(updatedBy: updaterName);
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text('All batch marks saved to Firestore successfully!'),
              ),
            ],
          ),
          backgroundColor: AppTheme.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    } else if ((markProv.sessionErrorMessage ?? '').isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(markProv.sessionErrorMessage!),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  Widget _buildBatchOrClassDropdown(
    MarkProvider markProv,
    AcademicProvider academic,
    List<ClassModel> myClasses,
  ) {
    final batches = academic.batches;
    final remainingBatches = batches
        .where((b) => !myClasses.any((c) => c.batchId == b.batchId || c.classId == b.batchId))
        .toList();
    final validValues = <String>{
      ...myClasses.map((c) => c.classId),
      ...remainingBatches.map((b) => b.batchId),
    };
    final rawSelected = markProv.selectedBatch?.batchId ?? markProv.selectedClass?.classId;
    final selectedValue = (rawSelected != null && validValues.contains(rawSelected))
        ? rawSelected
        : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: selectedValue,
          hint: Text('Select Batch or Class...', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMuted)),
          icon: const Icon(Icons.arrow_drop_down_rounded, color: AppTheme.textSecondary),
          items: [
            if (myClasses.isNotEmpty)
              ...myClasses.map((c) {
                return DropdownMenuItem<String>(
                  value: c.classId,
                  child: Row(
                    children: [
                      const Icon(Icons.school_outlined, size: 16, color: AppTheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${c.className} • ${c.batchName.isNotEmpty ? c.batchName : c.batchNumber} (${c.subject})',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ...remainingBatches.map((b) {
              return DropdownMenuItem<String>(
                value: b.batchId,
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome_motion_rounded, size: 16, color: AppTheme.secondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Batch: ${b.batchName} (${b.batchNumber})',
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          onChanged: (selectedId) {
            if (selectedId == null) return;
            final matchedClass = myClasses.where((c) => c.classId == selectedId).toList();
            if (matchedClass.isNotEmpty) {
              markProv.setSelectedClass(matchedClass.first, academic.students);
              if (matchedClass.first.subject.isNotEmpty) {
                _subjectController.text = matchedClass.first.subject;
                markProv.setSelectedSubject(matchedClass.first.subject, academic.students);
              }
              return;
            }

            final matchedBatch = remainingBatches.where((b) => b.batchId == selectedId).toList();
            if (matchedBatch.isNotEmpty) {
              markProv.setSelectedBatch(matchedBatch.first, academic.students);
            }
          },
        ),
      ),
    );
  }

  Widget _buildBatchActionBar(
    BuildContext context,
    MarkProvider markProv,
    String updaterName,
    bool isMobile,
  ) {
    final total = markProv.markEntries.length;
    final modifiedCount = markProv.markEntries.where((e) => e.isModified).length;
    final enteredCount = markProv.markEntries.where((e) => e.marksController.text.isNotEmpty).length;
    final hasErrors = markProv.markEntries.any((e) => e.errorText != null);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Students: $enteredCount / $total entered',
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                      if (modifiedCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.warning.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$modifiedCount unsaved',
                            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.warning),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _openBatchMarksPdf(context, markProv),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: const Text('Download / Print Marks PDF'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1D4314),
                          side: BorderSide(
                            color: const Color(0xFF1D4314).withValues(alpha: 0.45),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: markProv.isSavingBatch
                            ? null
                            : () => _saveAllBatchMarks(context, markProv, updaterName),
                        icon: markProv.isSavingBatch
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)),
                              )
                            : const Icon(Icons.save_rounded, size: 18),
                        label: Text(markProv.isSavingBatch ? 'Saving Batch...' : 'Save All Marks'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          backgroundColor: hasErrors ? AppTheme.textMuted : AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              )
            : Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'TOTAL: $total STUDENTS',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Students: $enteredCount / $total entered',
                    style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 12),
                  if (modifiedCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.warning.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$modifiedCount unsaved changes',
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.warning),
                      ),
                    ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: () => _openBatchMarksPdf(context, markProv),
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                    label: const Text('Download / Print Marks PDF'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1D4314),
                      side: BorderSide(
                        color: const Color(0xFF1D4314).withValues(alpha: 0.45),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: markProv.isSavingBatch
                        ? null
                        : () => _saveAllBatchMarks(context, markProv, updaterName),
                    icon: markProv.isSavingBatch
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)),
                          )
                        : const Icon(Icons.save_rounded, size: 18),
                    label: Text(markProv.isSavingBatch ? 'Saving Batch...' : 'Save All Marks'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      backgroundColor: hasErrors ? AppTheme.textMuted : AppTheme.primary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  // ==================== MODE B: SINGLE STUDENT ENTRY VIEW ====================
  Widget _buildSingleStudentMode(
    BuildContext context,
    MarkProvider markProv,
    AcademicProvider academic,
    AuthProvider auth,
    bool isMobile,
  ) {
    final allStudents = academic.students.where((s) => s.status == 'active').toList();
    final filteredStudents = allStudents.where((s) {
      if (_studentSearchQuery.isEmpty) return true;
      final q = _studentSearchQuery.toLowerCase();
      return s.name.toLowerCase().contains(q) ||
          s.rollNumber.toLowerCase().contains(q) ||
          s.registerNumber.toLowerCase().contains(q) ||
          s.batchName.toLowerCase().contains(q);
    }).toList()
      ..sort(StudentModel.compareByRollNumber);

    final selected = markProv.selectedSingleStudent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search & Student Selection Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.person_search_rounded, color: AppTheme.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Select Student',
                            style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                          ),
                          Text(
                            'Search by student name, roll number, or register number.',
                            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Search Box
                TextField(
                  controller: _studentSearchController,
                  style: GoogleFonts.inter(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Type student name, roll no, or batch...',
                    prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.textSecondary, size: 20),
                    suffixIcon: _studentSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _studentSearchController.clear();
                              setState(() {
                                _studentSearchQuery = '';
                              });
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  onChanged: (val) {
                    setState(() {
                      _studentSearchQuery = val.trim();
                    });
                  },
                ),
                const SizedBox(height: 12),

                // Search Results Dropdown / Picker
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: selected?.studentId,
                      hint: Text(
                        filteredStudents.isEmpty ? 'No matching students' : 'Select Student from list...',
                        style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMuted),
                      ),
                      icon: const Icon(Icons.arrow_drop_down_rounded, color: AppTheme.textSecondary),
                      items: filteredStudents.map((s) {
                        return DropdownMenuItem<String>(
                          value: s.studentId,
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryTint,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '#${s.rollNumber.isNotEmpty ? s.rollNumber : "-"}',
                                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${s.name} (${s.batchName.isNotEmpty ? s.batchName : "No Batch"})',
                                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (sId) {
                        if (sId != null) {
                          final found = allStudents.firstWhere((s) => s.studentId == sId);
                          markProv.selectSingleStudent(found);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Selected Student Details & Mark Input Form
        if (selected == null)
          _buildEmptyPrompt('Please search and select a student above to record their marks.')
        else if (markProv.isLoadingSingleMark)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(60.0),
              child: SpinKitFadingCircle(color: AppTheme.primary, size: 40),
            ),
          )
        else if (markProv.isExternalExam)
          _buildExternalQualificationForm(
            context,
            markProv,
            selected,
            auth.currentUser?.name ?? (_isAdminContext(auth) ? 'Administrator' : 'Teacher'),
            isMobile,
          )
        else
          _buildSingleStudentEntryForm(
            context,
            markProv,
            selected,
            auth.currentUser?.name ?? (_isAdminContext(auth) ? 'Administrator' : 'Teacher'),
            isMobile,
          ),
      ],
    );
  }

  Widget _buildSingleStudentEntryForm(
    BuildContext context,
    MarkProvider markProv,
    StudentModel student,
    String updaterName,
    bool isMobile,
  ) {
    final hasError = markProv.singleErrorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Student Profile Header Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                StudentAvatar(
                  photoUrl: student.photoUrl,
                  name: student.name,
                  radius: 28,
                  showInitialsFallback: true,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              student.name,
                              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.success.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Active',
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.success),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _buildDetailPill('Roll No: ${student.rollNumber.isNotEmpty ? student.rollNumber : "-"}'),
                          if (student.registerNumber.isNotEmpty)
                            _buildDetailPill('Reg: ${student.registerNumber}'),
                          _buildDetailPill('Batch: ${student.batchName.isNotEmpty ? student.batchName : "Standard"}'),
                        ],
                      ),
                      _buildSingleStudentPdfButton(context, student),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Mark Entry & Calculation Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mark Evaluation & Score Input',
                  style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enter marks obtained for ${markProv.examName} (${markProv.selectedSubject.isNotEmpty ? markProv.selectedSubject : "Subject"}).',
                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 20),

                // Inputs Row: Marks Obtained, Max Marks, Grade Badge, Percentage
                if (isMobile) ...[
                  TextField(
                    controller: markProv.singleMarksController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: hasError ? AppTheme.danger : AppTheme.textPrimary,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Marks Obtained',
                      hintText: 'e.g. 85',
                      prefixIcon: const Icon(Icons.edit_note_rounded, color: AppTheme.primary),
                      errorText: markProv.singleErrorText,
                    ),
                    onChanged: (val) => markProv.onSingleMarksChanged(val),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricTile(
                          label: 'Percentage',
                          value: '${markProv.singlePercentage.toStringAsFixed(1)}%',
                          color: markProv.singlePercentage >= 50 ? AppTheme.primary : AppTheme.danger,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildMetricTile(
                          label: 'Calculated Grade',
                          valueWidget: GradeBadge(grade: markProv.singleGrade),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: markProv.singleMarksController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: hasError ? AppTheme.danger : AppTheme.textPrimary,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Marks Obtained',
                            hintText: 'e.g. 85',
                            prefixIcon: const Icon(Icons.edit_note_rounded, color: AppTheme.primary),
                            errorText: markProv.singleErrorText,
                          ),
                          onChanged: (val) => markProv.onSingleMarksChanged(val),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: _buildMetricTile(
                          label: 'Percentage',
                          value: '${markProv.singlePercentage.toStringAsFixed(1)}%',
                          color: markProv.singlePercentage >= 50 ? AppTheme.primary : AppTheme.danger,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: _buildMetricTile(
                          label: 'Calculated Grade',
                          valueWidget: GradeBadge(grade: markProv.singleGrade),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),

                // Remarks Field
                TextField(
                  controller: markProv.singleRemarksController,
                  maxLines: 3,
                  style: GoogleFonts.inter(fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Teacher Remarks & Observations (Optional)',
                    hintText: 'e.g. Excellent recitation, needs practice with Tajweed rules...',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),

                // Save Mark Button
                ElevatedButton.icon(
                  onPressed: markProv.isSavingSingle
                      ? null
                      : () async {
                          final ok = await markProv.saveSingleMark(updatedBy: updaterName);
                          if (ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Row(
                                  children: [
                                    const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text('Mark for ${student.name} saved successfully!'),
                                    ),
                                  ],
                                ),
                                backgroundColor: AppTheme.success,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            );
                          }
                        },
                  icon: markProv.isSavingSingle
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)),
                        )
                      : const Icon(Icons.save_rounded, size: 20),
                  label: Text(markProv.isSavingSingle ? 'Saving Document...' : 'Save Student Mark'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                    backgroundColor: hasError ? AppTheme.textMuted : AppTheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMetricTile({required String label, String? value, Widget? valueWidget, Color? color}) {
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
          Text(
            label.toUpperCase(),
            style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.5),
          ),
          const SizedBox(height: 6),
          if (valueWidget != null)
            valueWidget
          else
            Text(
              value ?? '-',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color ?? AppTheme.textPrimary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textSecondary),
      ),
    );
  }

  Widget _buildEmptyPrompt(String message) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(48),
        child: Column(
          children: [
            Icon(Icons.assignment_turned_in_outlined, size: 48, color: AppTheme.textMuted.withValues(alpha: 0.7)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedbackBanner({required String message, required bool isError}) {
    final color = isError ? AppTheme.danger : AppTheme.success;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(fontSize: 13, color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== EXTERNAL / BOARD QUALIFICATION FORM (SSLC, ETC.) ====================
  Widget _buildExternalQualificationForm(
    BuildContext context,
    MarkProvider markProv,
    StudentModel student,
    String updaterName,
    bool isMobile,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Student Profile Header Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                StudentAvatar(
                  photoUrl: student.photoUrl,
                  name: student.name,
                  radius: 28,
                  showInitialsFallback: true,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              student.name,
                              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.workspace_premium_rounded, size: 14, color: Color(0xFF2563EB)),
                                const SizedBox(width: 4),
                                Text(
                                  'External Record',
                                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF2563EB)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _buildDetailPill('Roll No: ${student.rollNumber.isNotEmpty ? student.rollNumber : "-"}'),
                          if (student.registerNumber.isNotEmpty)
                            _buildDetailPill('Reg: ${student.registerNumber}'),
                          _buildDetailPill('Batch: ${student.batchName.isNotEmpty ? student.batchName : "Standard"}'),
                        ],
                      ),
                      _buildSingleStudentPdfButton(context, student),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Qualification Metadata Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.stars_rounded, color: Colors.amber.shade800, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Entering: ${markProv.examName}',
                      style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.amber.shade900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Board: ${markProv.boardNameController.text.trim().isNotEmpty ? markProv.boardNameController.text.trim() : "General / State Board"} • Year: ${markProv.yearOfPassingController.text.trim().isNotEmpty ? markProv.yearOfPassingController.text.trim() : "Current"}',
                      style: GoogleFonts.inter(fontSize: 12, color: Colors.amber.shade900),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Subject-wise Mark Addition Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Subject Marksheet',
                          style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryTint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Excel-like Table',
                            style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.primary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: Text(
                        'Enter marks obtained and maximum marks per subject. Grade and overall status auto-calculate in real time.',
                        style: GoogleFonts.inter(fontSize: 13, color: Colors.grey.shade700, height: 1.4),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Prominent Add Subject Button
                        ElevatedButton.icon(
                          onPressed: () => markProv.addExternalSubject(),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add Subject'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),

                        // Clear All Subjects with Confirmation Dialog
                        OutlinedButton.icon(
                          onPressed: markProv.externalSubjects.isEmpty
                              ? null
                              : () => _confirmClearAllSubjects(context, markProv),
                          icon: const Icon(Icons.delete_sweep_rounded, size: 16),
                          label: const Text('Clear All Subjects'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.danger,
                            side: BorderSide(
                              color: markProv.externalSubjects.isEmpty
                                  ? AppTheme.borderLight
                                  : AppTheme.danger.withValues(alpha: 0.6),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),

                        // Preset Templates: SSLC (10)
                        ActionChip(
                          avatar: const Icon(Icons.school_rounded, size: 14, color: AppTheme.primary),
                          label: const Text('Load SSLC (10)'),
                          backgroundColor: AppTheme.primaryTint,
                          side: const BorderSide(color: AppTheme.borderLight),
                          labelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primary),
                          onPressed: () => markProv.loadSSLCTemplate(),
                        ),

                        // Preset Templates: Plus Two Science (6)
                        ActionChip(
                          avatar: Icon(Icons.science_rounded, size: 14, color: Colors.teal.shade700),
                          label: const Text('Plus Two Science (6)'),
                          backgroundColor: Colors.teal.shade50,
                          side: BorderSide(color: Colors.teal.shade200),
                          labelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.teal.shade800),
                          onPressed: () => markProv.loadExternalSubjectsTemplate(kDefaultPlusTwoScienceSubjects),
                        ),

                        // Preset Templates: Plus Two Commerce (6)
                        ActionChip(
                          avatar: Icon(Icons.analytics_rounded, size: 14, color: Colors.indigo.shade700),
                          label: const Text('Plus Two Commerce (6)'),
                          backgroundColor: Colors.indigo.shade50,
                          side: BorderSide(color: Colors.indigo.shade200),
                          labelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.indigo.shade800),
                          onPressed: () => markProv.loadExternalSubjectsTemplate(kDefaultPlusTwoCommerceSubjects),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(color: AppTheme.borderLight, height: 1),
                const SizedBox(height: 16),

                // Excel-like Dynamic Spreadsheet Table with Horizontal Scrolling
                if (markProv.externalSubjects.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderLight, style: BorderStyle.solid),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          child: Icon(Icons.post_add_rounded, size: 36, color: Colors.grey.shade500),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No subjects added yet',
                          style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Click (+) Add Subject to start entering marks from scratch, or choose a preset template above.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => markProv.addExternalSubject(),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('(+) Add Subject'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => markProv.loadSSLCTemplate(),
                              icon: const Icon(Icons.school_rounded, size: 16),
                              label: const Text('Load SSLC 10 Subjects'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.primary,
                                side: const BorderSide(color: AppTheme.primary),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else
                  _buildSingleStudentSpreadsheetTable(context, markProv, isMobile),

                const SizedBox(height: 20),
                const Divider(color: AppTheme.borderLight, height: 1),
                const SizedBox(height: 16),

                // Real-Time Calculation Strip (Total, %, Grade, Passed / Needs Improvement)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: LayoutBuilder(
                    builder: (context, boxConstraints) {
                      final isNarrow = boxConstraints.maxWidth < 600;
                      final isPassed = markProv.externalOverallResult == 'Passed';

                      final tiles = [
                        _buildMetricTile(
                          label: 'Total Marks Scored',
                          value: '${markProv.externalTotalObtained.toStringAsFixed(1)} / ${markProv.externalTotalMax.toStringAsFixed(1)}',
                          color: AppTheme.textPrimary,
                        ),
                        _buildMetricTile(
                          label: 'Overall Percentage',
                          value: '${markProv.externalPercentage.toStringAsFixed(1)}%',
                          color: markProv.externalPercentage >= 50 ? AppTheme.primary : AppTheme.danger,
                        ),
                        _buildMetricTile(
                          label: 'Overall Grade',
                          valueWidget: GradeBadge(grade: markProv.externalOverallGrade),
                        ),
                        _buildMetricTile(
                          label: 'Overall Result',
                          valueWidget: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: isPassed ? AppTheme.success.withValues(alpha: 0.12) : AppTheme.danger.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isPassed ? AppTheme.success.withValues(alpha: 0.4) : AppTheme.danger.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isPassed ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                                  size: 16,
                                  color: isPassed ? AppTheme.success : AppTheme.danger,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    markProv.externalOverallResult,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: isPassed ? AppTheme.success : AppTheme.danger,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ];

                      if (isNarrow) {
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: tiles.asMap().entries.map((e) {
                            final isFullSpan = e.key == tiles.length - 1 || boxConstraints.maxWidth < 290;
                            final w = isFullSpan
                                ? boxConstraints.maxWidth
                                : (boxConstraints.maxWidth - 14) / 2;
                            return SizedBox(width: w, child: e.value);
                          }).toList(),
                        );
                      }

                      return Row(
                        children: tiles.map((t) => Expanded(child: t)).toList(),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),

                // Remarks Field
                TextField(
                  controller: markProv.singleRemarksController,
                  maxLines: 2,
                  style: GoogleFonts.inter(fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Overall Evaluation / Remarks (Optional)',
                    hintText: 'e.g. Eligible for Higher Studies / Passed in first attempt',
                    prefixIcon: Icon(Icons.comment_outlined, color: AppTheme.primary, size: 18),
                  ),
                ),
                const SizedBox(height: 24),

                // Save Button
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: double.infinity, minHeight: 50),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: markProv.isSavingExternal
                          ? null
                          : () async {
                              final success = await markProv.saveExternalQualification(updatedBy: updaterName);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      success
                                          ? 'Qualification "${markProv.examName}" recorded successfully!'
                                          : (markProv.sessionErrorMessage ?? 'Failed to save qualification.'),
                                    ),
                                    backgroundColor: success ? AppTheme.success : AppTheme.danger,
                                  ),
                                );
                              }
                            },
                      icon: markProv.isSavingExternal
                          ? const SpinKitFadingCircle(color: Colors.white, size: 20)
                          : const Icon(Icons.cloud_upload_rounded, color: Colors.white),
                      label: Flexible(
                        child: Text(
                          markProv.isSavingExternal
                              ? 'Saving Marksheet...'
                              : 'Save ${markProv.examName} Marksheet',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Excel-like spreadsheet table for Single Student Mode
  Widget _buildSingleStudentSpreadsheetTable(
    BuildContext context,
    MarkProvider markProv,
    bool isMobile,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 700),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
              horizontalMargin: 16,
              columnSpacing: 18,
              dataRowMinHeight: 52,
              dataRowMaxHeight: 60,
              columns: [
                DataColumn(
                  label: Text('#', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('SUBJECT NAME', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('MAX MARKS', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('MARKS OBTAINED', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('GRADE', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
                DataColumn(
                  label: Text('ACTION', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                ),
              ],
              rows: List.generate(markProv.externalSubjects.length, (index) {
                final s = markProv.externalSubjects[index];
                final hasError = s.errorText != null;

                return DataRow(
                  color: WidgetStateProperty.resolveWith<Color?>((states) {
                    if (index.isOdd) return const Color(0xFFFAFAFA);
                    return Colors.white;
                  }),
                  cells: [
                    // Index
                    DataCell(
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Center(
                          child: Text(
                            '${index + 1}',
                            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary),
                          ),
                        ),
                      ),
                    ),
                    // Subject Name (Editable)
                    DataCell(
                      SizedBox(
                        width: 220,
                        child: TextField(
                          controller: s.subjectController,
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: 'e.g. Mathematics',
                            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(8)),
                              borderSide: BorderSide(color: AppTheme.borderLight),
                            ),
                          ),
                          onChanged: (val) => markProv.onExternalSubjectNameChanged(index, val),
                        ),
                      ),
                    ),
                    // Max Marks
                    DataCell(
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: s.maxMarksController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: '100',
                            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(8)),
                              borderSide: BorderSide(color: AppTheme.borderLight),
                            ),
                          ),
                          onChanged: (val) => markProv.onExternalSubjectMaxChanged(index, val),
                        ),
                      ),
                    ),
                    // Marks Obtained
                    DataCell(
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: s.marksController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: hasError ? AppTheme.danger : AppTheme.textPrimary,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: '0',
                            errorText: s.errorText,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            fillColor: hasError ? AppTheme.danger.withValues(alpha: 0.05) : Colors.white,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: const BorderRadius.all(Radius.circular(8)),
                              borderSide: BorderSide(color: hasError ? AppTheme.danger : AppTheme.borderLight),
                            ),
                          ),
                          onChanged: (val) => markProv.onExternalSubjectMarkChanged(index, val),
                        ),
                      ),
                    ),
                    // Grade
                    DataCell(
                      GradeBadge(grade: s.grade),
                    ),
                    // Action
                    DataCell(
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.danger, size: 20),
                        tooltip: 'Delete Subject',
                        onPressed: () => markProv.removeExternalSubject(index),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  /// Confirmation dialog before clearing all external subjects
  Future<void> _confirmClearAllSubjects(BuildContext context, MarkProvider markProv) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delete_sweep_rounded, color: AppTheme.danger, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Clear All Subjects?',
                style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to clear all ${markProv.externalSubjects.length} subjects? All entered marks and subject names in this marksheet will be removed.',
          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Yes, Clear All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      markProv.clearAllExternalSubjects();
    }
  }

  // ==================== BATCH MULTI-SUBJECT DYNAMIC SUBJECT MANAGEMENT DIALOGS ====================
  void _showAddBatchSubjectDialog(BuildContext context, MarkProvider markProv) {
    final nameCtrl = TextEditingController();
    final maxCtrl = TextEditingController(text: '100');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primaryTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.add_task_rounded, color: AppTheme.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Add Batch Subject',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: ResponsiveUtils.dialogWidth(dialogCtx, maxWidth: 420),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add a subject for all ${markProv.batchMarksheetEntries.length} students in this batch.',
                    style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Subject Name *',
                      hintText: 'e.g. Islamic Studies, Arabic, Biology',
                      prefixIcon: Icon(Icons.menu_book_rounded, size: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a subject name' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: maxCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Maximum Marks (MAX) *',
                      hintText: '100',
                      prefixIcon: Icon(Icons.score_rounded, size: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                    ),
                    validator: (v) {
                      final val = double.tryParse(v?.trim() ?? '');
                      if (val == null || val <= 0) return 'Enter a valid maximum score > 0';
                      return null;
                    },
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
          ElevatedButton.icon(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                final name = nameCtrl.text.trim();
                final maxMarks = double.tryParse(maxCtrl.text.trim()) ?? 100.0;
                markProv.addBatchSubject(name, maxMarks);
                Navigator.pop(dialogCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Subject "$name" added for all students!'),
                    backgroundColor: AppTheme.success,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                );
              }
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Subject'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  void _showEditBatchSubjectDialog(BuildContext context, MarkProvider markProv, int index) {
    if (index < 0 || index >= markProv.batchSubjects.length) return;
    final currentSub = markProv.batchSubjects[index];

    final nameCtrl = TextEditingController(text: currentSub.name);
    final maxCtrl = TextEditingController(
      text: currentSub.maxMarks.toInt() == currentSub.maxMarks
          ? currentSub.maxMarks.toInt().toString()
          : currentSub.maxMarks.toString(),
    );
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.info.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.edit_note_rounded, color: AppTheme.info, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Edit Batch Subject',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: ResponsiveUtils.dialogWidth(dialogCtx, maxWidth: 420),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Renaming or updating maximum marks will synchronize across all students.',
                    style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Subject Name *',
                      prefixIcon: Icon(Icons.menu_book_rounded, size: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a subject name' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: maxCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Maximum Marks (MAX) *',
                      prefixIcon: Icon(Icons.score_rounded, size: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                    ),
                    validator: (v) {
                      final val = double.tryParse(v?.trim() ?? '');
                      if (val == null || val <= 0) return 'Enter a valid maximum score > 0';
                      return null;
                    },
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
          ElevatedButton.icon(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                final newName = nameCtrl.text.trim();
                final newMax = double.tryParse(maxCtrl.text.trim()) ?? currentSub.maxMarks;
                markProv.updateBatchSubject(index, newName, newMax);
                Navigator.pop(dialogCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Subject "$newName" updated across all student marksheets!'),
                    backgroundColor: AppTheme.info,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                );
              }
            },
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Save Changes'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteBatchSubjectDialog(BuildContext context, MarkProvider markProv, int index) {
    if (index < 0 || index >= markProv.batchSubjects.length) return;
    final subject = markProv.batchSubjects[index];

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delete_forever_rounded, color: AppTheme.danger, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Remove Subject?',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to remove "${subject.name}" from this batch? '
          'Any marks entered for this subject will be removed for all students in this batch.',
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final removedName = subject.name;
              markProv.removeBatchSubject(index);
              Navigator.pop(dialogCtx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Subject "$removedName" removed from batch.'),
                  backgroundColor: AppTheme.danger,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              );
            },
            icon: const Icon(Icons.delete_rounded, size: 18),
            label: const Text('Delete Subject'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== BATCH MULTI-SUBJECT MARKSHEET VIEW ====================
  Widget _buildBatchMultiSubjectSection(
    BuildContext context,
    MarkProvider markProv,
    AcademicProvider academic,
    String updaterName,
    bool isMobile,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Action & Status Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 650;
                final totalStudents = markProv.batchMarksheetEntries.length;

                final info = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Multi-Subject Marksheet Entry',
                          style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryTint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$totalStudents Students',
                            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Exam: ${markProv.examName} • ${markProv.batchSubjects.length} Subject(s) Configured (Total Max: ${markProv.batchSubjectsTotalMax.toInt()})',
                      style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                  ],
                );

                final actionBtns = Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openBatchMarksPdf(context, markProv),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: const Text('Download / Print Marks PDF'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1D4314),
                        side: BorderSide(
                          color: const Color(0xFF1D4314).withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showAddBatchSubjectDialog(context, markProv),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Subject'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primary,
                        side: const BorderSide(color: AppTheme.primary),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: markProv.isSavingBatchMarksheets
                          ? null
                          : () async {
                              final ok = await markProv.saveBatchMultiSubjectMarksheets(updatedBy: updaterName);
                              if (ok && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Row(
                                      children: [
                                        Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                                        SizedBox(width: 10),
                                        Expanded(
                                          child: Text('All student marksheets saved to Firestore successfully!'),
                                        ),
                                      ],
                                    ),
                                    backgroundColor: AppTheme.success,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                );
                              }
                            },
                      icon: markProv.isSavingBatchMarksheets
                          ? const SpinKitFadingCircle(color: Colors.white, size: 18)
                          : const Icon(Icons.cloud_upload_rounded, size: 18),
                      label: Text(markProv.isSavingBatchMarksheets ? 'Saving All...' : 'Save All Batch Marksheets'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      info,
                      const SizedBox(height: 14),
                      actionBtns,
                    ],
                  );
                }

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: info),
                    actionBtns,
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Dedicated "Manage Batch Subjects" Configuration Section
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row
                LayoutBuilder(
                  builder: (context, headerConstraints) {
                    final isNarrowHeader = headerConstraints.maxWidth < 560;
                    final titleRow = Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryTint,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.tune_rounded, color: AppTheme.primary, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Manage Batch Subjects',
                                style: GoogleFonts.outfit(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              Text(
                                '${markProv.batchSubjects.length} subjects configured • Total Max: ${markProv.batchSubjectsTotalMax.toInt()}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                    final actionControls = Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // Preset templates dropdown
                        PopupMenuButton<String>(
                          tooltip: 'Load Preset Template',
                          offset: const Offset(0, 40),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.auto_stories_rounded, size: 16, color: AppTheme.textPrimary),
                                const SizedBox(width: 6),
                                Text(
                                  'Templates',
                                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                                ),
                                const Icon(Icons.arrow_drop_down_rounded, size: 18, color: AppTheme.textSecondary),
                              ],
                            ),
                          ),
                          onSelected: (val) {
                            if (val == 'sslc') {
                              markProv.setBatchSubjectsTemplate(kDefaultSSLCSubjects);
                            } else if (val == 'plus_two_science') {
                              markProv.setBatchSubjectsTemplate(kDefaultPlusTwoScienceSubjects);
                            } else if (val == 'plus_two_commerce') {
                              markProv.setBatchSubjectsTemplate(kDefaultPlusTwoCommerceSubjects);
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'sslc',
                              child: Text('SSLC (10 Subjects)'),
                            ),
                            const PopupMenuItem(
                              value: 'plus_two_science',
                              child: Text('Plus Two Science (6 Subjects)'),
                            ),
                            const PopupMenuItem(
                              value: 'plus_two_commerce',
                              child: Text('Plus Two Commerce (6 Subjects)'),
                            ),
                          ],
                        ),
                        // Add Subject Button
                        ElevatedButton.icon(
                          onPressed: () => _showAddBatchSubjectDialog(context, markProv),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Add Subject'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    );

                    if (isNarrowHeader) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          titleRow,
                          const SizedBox(height: 12),
                          actionControls,
                        ],
                      );
                    }
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: titleRow),
                        const SizedBox(width: 8),
                        actionControls,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                const Divider(color: AppTheme.borderLight, height: 1),
                const SizedBox(height: 14),

                // Subjects chips / list
                if (markProv.batchSubjects.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: Column(
                        children: [
                          Text('No subjects configured for this batch.', style: GoogleFonts.inter(color: AppTheme.textMuted)),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: () => _showAddBatchSubjectDialog(context, markProv),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add First Subject'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: List.generate(markProv.batchSubjects.length, (sIdx) {
                      final bSub = markProv.batchSubjects[sIdx];
                      return Container(
                        padding: const EdgeInsets.only(left: 10, right: 4, top: 4, bottom: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '#${sIdx + 1}',
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                            ),
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: isMobile ? 105 : 160),
                              child: Text(
                                bSub.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryTint,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'MAX ${bSub.maxMarks.toInt()}',
                                style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.primary),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.edit_rounded, size: 16, color: AppTheme.textSecondary),
                              tooltip: 'Edit Subject',
                              splashRadius: 16,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                              onPressed: () => _showEditBatchSubjectDialog(context, markProv, sIdx),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, size: 16, color: AppTheme.danger),
                              tooltip: 'Delete Subject',
                              splashRadius: 16,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                              onPressed: () => _showDeleteBatchSubjectDialog(context, markProv, sIdx),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // List of Expandable Student Marksheet Cards
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: markProv.batchMarksheetEntries.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final bEntry = markProv.batchMarksheetEntries[index];
            final student = bEntry.student;
            final isPassed = bEntry.overallResult == 'Passed';

            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppTheme.borderLight),
              ),
              child: ExpansionTile(
                initiallyExpanded: bEntry.isExpanded,
                onExpansionChanged: (_) => markProv.toggleBatchStudentExpansion(index),
                tilePadding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 18, vertical: 6),
                leading: StudentAvatar(
                  photoUrl: student.photoUrl,
                  name: student.name,
                  radius: 20,
                  showInitialsFallback: true,
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        student.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '#${student.rollNumber.isNotEmpty ? student.rollNumber : "-"}',
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                      ),
                    ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Score: ${bEntry.totalObtained.toStringAsFixed(1)} / ${bEntry.totalMax.toStringAsFixed(0)} (${bEntry.percentage.toStringAsFixed(1)}%)',
                      style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                    if (isMobile) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          GradeBadge(grade: bEntry.overallGrade),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isPassed ? AppTheme.success.withValues(alpha: 0.12) : AppTheme.danger.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              bEntry.overallResult,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isPassed ? AppTheme.success : AppTheme.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                trailing: isMobile
                    ? Icon(
                        bEntry.isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        color: AppTheme.textSecondary,
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GradeBadge(grade: bEntry.overallGrade),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isPassed ? AppTheme.success.withValues(alpha: 0.12) : AppTheme.danger.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              bEntry.overallResult,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isPassed ? AppTheme.success : AppTheme.danger,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            bEntry.isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                            color: AppTheme.textSecondary,
                          ),
                        ],
                      ),
                children: [
                  const Divider(color: AppTheme.borderLight, height: 1),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 650),
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                          horizontalMargin: 12,
                          columnSpacing: 16,
                          dataRowMinHeight: 48,
                          dataRowMaxHeight: 56,
                          columns: [
                            DataColumn(
                              label: Text('#', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                            ),
                            DataColumn(
                              label: Text('SUBJECT', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                            ),
                            DataColumn(
                              label: Text('MAX', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                            ),
                            DataColumn(
                              label: Text('OBTAINED', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                            ),
                            DataColumn(
                              label: Text('GRADE', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                            ),
                          ],
                          rows: List.generate(bEntry.subjectEntries.length, (sIdx) {
                            final s = bEntry.subjectEntries[sIdx];
                            final hasErr = s.errorText != null;

                            return DataRow(
                              color: WidgetStateProperty.resolveWith<Color?>((states) {
                                if (sIdx.isOdd) return const Color(0xFFFAFAFA);
                                return Colors.white;
                              }),
                              cells: [
                                DataCell(Text('${sIdx + 1}', style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textMuted))),
                                DataCell(
                                  Text(
                                    s.subjectController.text,
                                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                                  ),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 70,
                                    child: TextField(
                                      controller: s.maxMarksController,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.all(Radius.circular(6)),
                                          borderSide: BorderSide(color: AppTheme.borderLight),
                                        ),
                                      ),
                                      onChanged: (val) => markProv.onBatchSubjectMaxChanged(student.studentId, sIdx, val),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 85,
                                    child: TextField(
                                      controller: s.marksController,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: hasErr ? AppTheme.danger : AppTheme.textPrimary,
                                      ),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        hintText: '0',
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                        fillColor: hasErr ? AppTheme.danger.withValues(alpha: 0.05) : Colors.white,
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: const BorderRadius.all(Radius.circular(6)),
                                          borderSide: BorderSide(color: hasErr ? AppTheme.danger : AppTheme.borderLight),
                                        ),
                                      ),
                                      onChanged: (val) => markProv.onBatchSubjectMarkChanged(student.studentId, sIdx, val),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  GradeBadge(grade: s.grade),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Step-by-step Roll-Number-wise animated mark entry wizard matching the
/// Daily Report card UI for both Admin and Teacher consoles.
class _BatchMarksStepWizardCard extends StatefulWidget {
  final MarkProvider markProv;
  final String updaterName;
  final bool isMobile;
  final Future<void> Function() onSaveAll;

  const _BatchMarksStepWizardCard({
    required this.markProv,
    required this.updaterName,
    required this.isMobile,
    required this.onSaveAll,
  });

  @override
  State<_BatchMarksStepWizardCard> createState() =>
      _BatchMarksStepWizardCardState();
}

class _BatchMarksStepWizardCardState extends State<_BatchMarksStepWizardCard> {
  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  int _currentIndex = 0;
  bool _movingForward = true;
  late String _sessionKey;
  final Map<String, FocusNode> _marksFocusNodes = {};
  final ScrollController _rollStripController = ScrollController();

  @override
  void initState() {
    super.initState();
    _sessionKey = _buildSessionKey(widget.markProv);
    _scheduleFocusMarks(force: false);
  }

  @override
  void didUpdateWidget(covariant _BatchMarksStepWizardCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextKey = _buildSessionKey(widget.markProv);
    final entries = widget.markProv.markEntries;
    if (nextKey != _sessionKey) {
      _sessionKey = nextKey;
      _currentIndex = 0;
      _movingForward = true;
      _pruneUnusedFocusNodes(entries);
      _scheduleFocusMarks(force: false);
    } else if (entries.isNotEmpty && _currentIndex >= entries.length) {
      _currentIndex = entries.length - 1;
    }
  }

  @override
  void dispose() {
    for (final node in _marksFocusNodes.values) {
      node.dispose();
    }
    _marksFocusNodes.clear();
    _rollStripController.dispose();
    super.dispose();
  }

  String _buildSessionKey(MarkProvider p) {
    final ids = p.markEntries.map((e) => e.student.studentId).join(',');
    return '${p.selectedClass?.classId ?? ''}|${p.selectedBatch?.batchId ?? ''}|${p.selectedSubject}|${p.examName}|$ids';
  }

  FocusNode _focusNodeFor(String studentId) {
    return _marksFocusNodes.putIfAbsent(studentId, () => FocusNode());
  }

  void _pruneUnusedFocusNodes(List<StudentMarkEntry> entries) {
    final validIds = entries.map((e) => e.student.studentId).toSet();
    final staleIds =
        _marksFocusNodes.keys.where((id) => !validIds.contains(id)).toList();
    for (final id in staleIds) {
      _marksFocusNodes.remove(id)?.dispose();
    }
  }

  void _scheduleFocusMarks({required bool force}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final entries = widget.markProv.markEntries;
      if (entries.isEmpty || _currentIndex >= entries.length) return;
      if (!force) {
        final primaryWidget = FocusManager.instance.primaryFocus?.context?.widget;
        if (primaryWidget is EditableText) return;
      }
      final node = _focusNodeFor(entries[_currentIndex].student.studentId);
      if (node.canRequestFocus) {
        node.requestFocus();
      }
    });
  }

  void _scrollRollStripTo(int index) {
    if (!_rollStripController.hasClients) return;
    final target = (index * 62.0 - 90.0).clamp(
      0.0,
      _rollStripController.position.maxScrollExtent,
    );
    _rollStripController.animateTo(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _goToIndex(int nextIndex, List<StudentMarkEntry> entries) {
    if (entries.isEmpty) return;
    final bounded = nextIndex.clamp(0, entries.length - 1);
    if (bounded == _currentIndex) return;
    setState(() {
      _movingForward = bounded >= _currentIndex;
      _currentIndex = bounded;
    });
    _scrollRollStripTo(bounded);
    _scheduleFocusMarks(force: true);
  }

  void _handleNext(List<StudentMarkEntry> entries) {
    if (entries.isEmpty) return;
    final current = entries[_currentIndex];
    if (current.errorText != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please fix the mark for ${current.student.name}: ${current.errorText}',
          ),
          backgroundColor: AppTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _scheduleFocusMarks(force: true);
      return;
    }
    if (_currentIndex < entries.length - 1) {
      _goToIndex(_currentIndex + 1, entries);
    }
  }

  static String _formatNum(double value) {
    return value.truncateToDouble() == value
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final markProv = widget.markProv;
    final entries = markProv.markEntries;
    if (entries.isEmpty) return const SizedBox.shrink();

    final safeIndex = _currentIndex.clamp(0, entries.length - 1);
    final entry = entries[safeIndex];
    final total = entries.length;
    final enteredCount =
        entries.where((e) => e.marksController.text.trim().isNotEmpty).length;
    final modifiedCount = entries.where((e) => e.isModified).length;
    final hasAnyErrors = entries.any((e) => e.errorText != null);
    final progress = (safeIndex + 1) / total;

    final rollDisplay = entry.student.rollNumber.trim().isNotEmpty
        ? entry.student.rollNumber.trim()
        : '${safeIndex + 1}';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(widget.isMobile ? 16 : 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _forestGreen.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: _forestGreen.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Step Indicator & Entered Progress Pill
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: _emeraldMint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.checklist_rtl_rounded,
                      color: _forestGreen,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    'Student ${safeIndex + 1} of $total \u2022 Roll #$rollDisplay',
                    style: GoogleFonts.outfit(
                      fontSize: widget.isMobile ? 14.5 : 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _emeraldMint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Students: $enteredCount / $total entered',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: _forestGreen,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (modifiedCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.warning.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$modifiedCount unsaved',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.warning,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Smooth Horizontal Emerald Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 1 / total, end: progress),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 7,
                  backgroundColor: const Color(0xFFE8EEF2),
                  valueColor: const AlwaysStoppedAnimation<Color>(_forestGreen),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Compact Horizontal Roll-Number Quick-Jump Strip
          SizedBox(
            height: 30,
            child: ListView.separated(
              controller: _rollStripController,
              scrollDirection: Axis.horizontal,
              itemCount: entries.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, idx) {
                final item = entries[idx];
                final isCurrent = idx == safeIndex;
                final hasEntered =
                    item.marksController.text.trim().isNotEmpty;
                final hasErr = item.errorText != null;
                final rText = item.student.rollNumber.trim().isNotEmpty
                    ? item.student.rollNumber.trim()
                    : '${idx + 1}';

                final Color bg = isCurrent
                    ? _forestGreen
                    : (hasErr
                        ? AppTheme.danger.withValues(alpha: 0.10)
                        : (hasEntered
                            ? _emeraldMint
                            : const Color(0xFFF3F6F4)));
                final Color fg = isCurrent
                    ? Colors.white
                    : (hasErr
                        ? AppTheme.danger
                        : (hasEntered ? _forestGreen : AppTheme.textSecondary));

                return Material(
                  color: bg,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    onTap: () => _goToIndex(idx, entries),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isCurrent
                              ? _forestGreen
                              : (hasErr
                                  ? AppTheme.danger.withValues(alpha: 0.4)
                                  : AppTheme.borderLight),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '#$rText',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                          if (hasEntered && !hasErr) ...[
                            const SizedBox(width: 3),
                            Icon(
                              Icons.check_rounded,
                              size: 12,
                              color: fg,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          // Animated One-Student-at-a-Time Slide Card
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final isIncoming =
                  child.key == ValueKey<String>(entry.student.studentId);
              final beginOffset = isIncoming
                  ? Offset(_movingForward ? 0.14 : -0.14, 0)
                  : Offset(_movingForward ? -0.14 : 0.14, 0);
              return SlideTransition(
                position: Tween<Offset>(
                  begin: beginOffset,
                  end: Offset.zero,
                ).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              );
            },
            child: KeyedSubtree(
              key: ValueKey<String>(entry.student.studentId),
              child: _buildStudentMarkSlide(
                context: context,
                markProv: markProv,
                entry: entry,
                rollDisplay: rollDisplay,
                hasNext: safeIndex < total - 1,
                onSubmitNext: () => _handleNext(entries),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Smooth Step Navigation Footer (Previous / Next -> Save All Marks)
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 420;
              final isLast = safeIndex >= total - 1;

              final prevBtn = OutlinedButton.icon(
                onPressed: safeIndex > 0 && !markProv.isSavingBatch
                    ? () => _goToIndex(safeIndex - 1, entries)
                    : null,
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: Text(
                  'Previous',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: isNarrow ? 13 : 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _forestGreen,
                  disabledForegroundColor: AppTheme.textMuted.withValues(alpha: 0.5),
                  side: BorderSide(
                    color: safeIndex > 0
                        ? _forestGreen.withValues(alpha: 0.35)
                        : AppTheme.borderLight,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: isNarrow ? 12 : 18,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              );

              final Widget primaryBtn;
              if (isLast) {
                primaryBtn = ElevatedButton.icon(
                  onPressed: markProv.isSavingBatch ? null : widget.onSaveAll,
                  icon: markProv.isSavingBatch
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                          ),
                        )
                      : const Icon(Icons.save_rounded, size: 18),
                  label: Text(
                    markProv.isSavingBatch
                        ? 'Saving...'
                        : 'Save All Marks',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: isNarrow ? 13 : 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        hasAnyErrors ? AppTheme.textMuted : _forestGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(
                      horizontal: isNarrow ? 14 : 22,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                );
              } else {
                primaryBtn = ElevatedButton(
                  onPressed: () => _handleNext(entries),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _forestGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(
                      horizontal: isNarrow ? 14 : 22,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          'Next',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: isNarrow ? 13.5 : 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
                );
              }

              return Row(
                children: [
                  Expanded(flex: 1, child: prevBtn),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: primaryBtn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStudentMarkSlide({
    required BuildContext context,
    required MarkProvider markProv,
    required StudentMarkEntry entry,
    required String rollDisplay,
    required bool hasNext,
    required VoidCallback onSubmitNext,
  }) {
    final hasInput = entry.marksController.text.trim().isNotEmpty;
    final hasError = entry.errorText != null;
    final maxText = _formatNum(entry.maxMarks);
    final pct = entry.percentage.clamp(0.0, 100.0);
    final pctColor = !hasInput
        ? AppTheme.textMuted
        : (pct >= 60
            ? _forestGreen
            : (pct >= 30 ? const Color(0xFFD97706) : AppTheme.danger));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Student Profile Header Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FBF9),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _forestGreen.withValues(alpha: 0.12)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              StudentAvatar(
                photoUrl: entry.student.photoUrl,
                name: entry.student.name,
                radius: 23,
                showInitialsFallback: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.student.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _forestGreen,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '#$rollDisplay',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (entry.student.registerNumber.trim().isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Text(
                              'Adm: ${entry.student.registerNumber.trim()}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        if (entry.isModified)
                          Text(
                            '● Unsaved',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.warning,
                            ),
                          )
                        else if (entry.existingMarkId != null)
                          Text(
                            '✓ Saved',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.success,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GradeBadge(
                grade: hasInput ? entry.grade : '',
                fontSize: 13.5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Marks Input Row / Responsive Columns
        LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 430;
            final marksField = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MARKS OBTAINED *',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: entry.marksController,
                  focusNode: _focusNodeFor(entry.student.studentId),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction:
                      hasNext ? TextInputAction.next : TextInputAction.done,
                  onSubmitted: (_) {
                    if (hasNext) {
                      onSubmitNext();
                    }
                  },
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: hasError ? AppTheme.danger : AppTheme.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: '0 - $maxText',
                    suffixText: '/ $maxText',
                    suffixStyle: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted,
                    ),
                    filled: true,
                    fillColor: hasError
                        ? AppTheme.danger.withValues(alpha: 0.05)
                        : const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: hasError ? AppTheme.danger : AppTheme.borderLight,
                        width: 1.3,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: hasError ? AppTheme.danger : _forestGreen,
                        width: 1.8,
                      ),
                    ),
                  ),
                  onChanged: (val) =>
                      markProv.onMarksChanged(entry.student.studentId, val),
                ),
                if (hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 5, left: 2),
                    child: Text(
                      entry.errorText ?? 'Invalid mark',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.danger,
                      ),
                    ),
                  ),
              ],
            );

            final maxField = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MAX MARKS',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: entry.maxMarksController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: '100',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppTheme.borderLight),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: _forestGreen,
                        width: 1.6,
                      ),
                    ),
                  ),
                  onChanged: (val) =>
                      markProv.onMaxMarksChanged(entry.student.studentId, val),
                ),
              ],
            );

            if (isCompact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  marksField,
                  const SizedBox(height: 12),
                  maxField,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: marksField),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: maxField),
              ],
            );
          },
        ),
        const SizedBox(height: 14),

        // Live Percentage & Grade Summary Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FBFA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'LIVE PERCENTAGE',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        Text(
                          hasInput
                              ? '${entry.percentage.toStringAsFixed(1)}%'
                              : 'Not Entered',
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: pctColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: hasInput ? (pct / 100.0) : 0.0,
                        minHeight: 7,
                        backgroundColor: const Color(0xFFE5ECE7),
                        valueColor: AlwaysStoppedAnimation<Color>(pctColor),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
