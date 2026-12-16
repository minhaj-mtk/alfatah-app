import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'teacher_shell_screen.dart';
import '../../providers/academic_provider.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../widgets/student_avatar.dart';
import '../../models/student_model.dart';
import '../admin/student_detail_screen.dart';
import '../../widgets/student_details_modal_sheet.dart';

class TeacherStudentsScreen extends StatefulWidget {
  final bool embedded;
  const TeacherStudentsScreen({super.key, this.embedded = false});

  @override
  State<TeacherStudentsScreen> createState() => _TeacherStudentsScreenState();
}

class _TeacherStudentsScreenState extends State<TeacherStudentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedBatchFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openStudentProfile(StudentModel student, {int initialTabIndex = 0}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StudentDetailScreen(
          student: student,
          studentId: student.studentId,
          batchId: student.batchId,
          initialTabIndex: initialTabIndex,
        ),
        settings: RouteSettings(
          name: AppRoutes.studentDetail,
          arguments: student,
        ),
      ),
    );
  }

  void _showStudentQuickSheet(StudentModel student) {
    StudentDetailsModalSheet.show(context, student: student);
  }

  String _standardizeBatchName(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Batch';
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

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);

    // Show ALL students and ALL batches in the academy
    final allStudents = academic.students;
    final allBatches = academic.batches;

    final filteredStudents = allStudents.where((st) {
      final query = _searchQuery.trim().toLowerCase();
      final matchesQuery = query.isEmpty ||
          st.name.toLowerCase().contains(query) ||
          st.rollNumber.toLowerCase().contains(query) ||
          st.registerNumber.toLowerCase().contains(query) ||
          st.batchName.toLowerCase().contains(query);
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
            // Status Badge Header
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
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.people_alt_rounded, color: AppTheme.primary, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        'Enrolled Students: ${filteredStudents.length} of ${allStudents.length}',
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Search and Filter Bar (Responsive for Mobile & Desktop)
            if (isMobile) ...[
              TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val),
                style: GoogleFonts.inter(color: AppTheme.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search student by name or roll...',
                  hintStyle: GoogleFonts.inter(color: AppTheme.textMuted),
                  prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primary),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18, color: AppTheme.textMuted),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.borderLight),
                  ),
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
                        child: Text(
                          'All Batches (${allStudents.length})',
                          style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.bold),
                        ),
                      ),
                      ...allBatches.map((b) {
                        final count = allStudents.where((s) => s.batchId == b.batchId).length;
                        return DropdownMenuItem<String?>(
                          value: b.batchId,
                          child: Text(
                            '${b.batchName} (${b.batchNumber}) • $count Students',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(color: AppTheme.textPrimary),
                          ),
                        );
                      }),
                    ],
                    onChanged: (val) => setState(() => _selectedBatchFilter = val),
                  ),
                ),
              ),
            ] else ...[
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
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18, color: AppTheme.textMuted),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppTheme.borderLight),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppTheme.borderLight),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: Container(
                      height: 50,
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
                              child: Text(
                                'All Batches (${allStudents.length})',
                                style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.bold),
                              ),
                            ),
                            ...allBatches.map((b) {
                              final count = allStudents.where((s) => s.batchId == b.batchId).length;
                              return DropdownMenuItem<String?>(
                                value: b.batchId,
                                child: Text(
                                  '${b.batchName} (${b.batchNumber}) • $count Students',
                                  style: GoogleFonts.inter(color: AppTheme.textPrimary),
                                ),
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
            ],
            const SizedBox(height: 16),

            // Students List (Scrollable ListView.builder of Clean Cards)
            Expanded(
              child: filteredStudents.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_outline_rounded, size: 48, color: AppTheme.textMuted.withValues(alpha: 0.5)),
                          const SizedBox(height: 12),
                          Text(
                            allStudents.isEmpty
                                ? 'No students enrolled yet in the academy.'
                                : 'No students match your search filter.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 14),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.only(bottom: isMobile ? 96 : 24),
                      itemCount: filteredStudents.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final st = filteredStudents[index];

                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(color: Colors.grey.shade200),
                          ),
                          clipBehavior: Clip.antiAlias,
                          color: Colors.white,
                          child: InkWell(
                            onTap: () => _openStudentProfile(st),
                            onLongPress: () => _showStudentQuickSheet(st),
                            borderRadius: BorderRadius.circular(14),
                            splashColor: AppTheme.primary.withValues(alpha: 0.08),
                            highlightColor: AppTheme.primary.withValues(alpha: 0.04),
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
                                        radius: 22,
                                        showInitialsFallback: true,
                                      ),
                                      const SizedBox(width: 12),

                                      // Student Name & Subtitle
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    st.name,
                                                    style: GoogleFonts.inter(
                                                      fontSize: 15,
                                                      fontWeight: FontWeight.bold,
                                                      color: AppTheme.textPrimary,
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                if (st.registerNumber.isNotEmpty) ...[
                                                  const SizedBox(width: 8),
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
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Roll No: ${st.rollNumber} • Class: ${_standardizeBatchName(st.batchName)}',
                                              style: GoogleFonts.inter(
                                                fontSize: 12,
                                                color: AppTheme.textSecondary,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),

                                  // Place, phone number & optional email below subtitle
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 14,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      if (st.place.trim().isNotEmpty)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.location_on_outlined, size: 13, color: AppTheme.textMuted),
                                            const SizedBox(width: 5),
                                            Flexible(
                                              child: Text(
                                                st.place.trim(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                              ),
                                            ),
                                          ],
                                        ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.phone_outlined, size: 13, color: AppTheme.textMuted),
                                          const SizedBox(width: 5),
                                          Flexible(
                                            child: Text(
                                              st.phone.trim().isNotEmpty ? st.phone.trim() : 'No phone provided',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                fontSize: 12,
                                                color: st.phone.trim().isNotEmpty ? AppTheme.textSecondary : AppTheme.textMuted,
                                                fontStyle: st.phone.trim().isNotEmpty ? FontStyle.normal : FontStyle.italic,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (st.email.trim().isNotEmpty)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.email_outlined, size: 13, color: AppTheme.textMuted),
                                            const SizedBox(width: 5),
                                            Flexible(
                                              child: Text(
                                                st.email.trim(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),

                                  // Bottom Divider & Action Strip with View Profile Button
                                  const SizedBox(height: 12),
                                  const Divider(height: 1, color: AppTheme.borderLight),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      // Status Badge
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: st.status.toLowerCase() == 'active'
                                              ? AppTheme.success.withValues(alpha: 0.1)
                                              : Colors.grey.shade100,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: st.status.toLowerCase() == 'active'
                                                ? AppTheme.success.withValues(alpha: 0.25)
                                                : Colors.grey.shade300,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: st.status.toLowerCase() == 'active'
                                                    ? AppTheme.success
                                                    : AppTheme.textMuted,
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              st.status.toUpperCase(),
                                              style: GoogleFonts.inter(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: st.status.toLowerCase() == 'active'
                                                    ? AppTheme.success
                                                    : AppTheme.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),

                                      // Right-aligned compact action pills: Sulook & View Profile
                                      Flexible(
                                        child: Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          alignment: WrapAlignment.end,
                                          children: [
                                            Material(
                                              color: Colors.transparent,
                                              borderRadius: BorderRadius.circular(20),
                                              child: InkWell(
                                                onTap: () => _openStudentProfile(st, initialTabIndex: 1),
                                                borderRadius: BorderRadius.circular(20),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFFE8F5E9),
                                                    borderRadius: BorderRadius.circular(20),
                                                    border: Border.all(
                                                      color: const Color(0xFF1D4314).withValues(alpha: 0.25),
                                                      width: 1,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      const Icon(
                                                        Icons.assignment_turned_in_outlined,
                                                        size: 13,
                                                        color: Color(0xFF1D4314),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        'Sulook',
                                                        style: GoogleFonts.inter(
                                                          fontSize: 11.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: const Color(0xFF1D4314),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Material(
                                              color: Colors.transparent,
                                              borderRadius: BorderRadius.circular(20),
                                              child: InkWell(
                                                onTap: () => _openStudentProfile(st),
                                                borderRadius: BorderRadius.circular(20),
                                                splashColor: AppTheme.primary.withValues(alpha: 0.16),
                                                highlightColor: AppTheme.primary.withValues(alpha: 0.08),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.primaryTint,
                                                    borderRadius: BorderRadius.circular(20),
                                                    border: Border.all(
                                                      color: AppTheme.primary.withValues(alpha: 0.35),
                                                      width: 1,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      const Icon(
                                                        Icons.visibility_outlined,
                                                        size: 14,
                                                        color: AppTheme.primary,
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Text(
                                                        'View Profile',
                                                        style: GoogleFonts.inter(
                                                          fontSize: 11.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: AppTheme.primary,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      const Icon(
                                                        Icons.arrow_forward_ios_rounded,
                                                        size: 10,
                                                        color: AppTheme.primary,
                                                      ),
                                                    ],
                                                  ),
                                                ),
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
                        );
                      },
                    ),
            ),
          ],
        ),
      );

    if (widget.embedded) return content;

    return TeacherShellScreen(
      initialIndex: 3,
      title: 'Enrolled Students',
      activeRoute: AppRoutes.teacherStudents,
      child: content,
    );
  }
}
