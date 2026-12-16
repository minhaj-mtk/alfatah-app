import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../../../models/class_model.dart';
import '../../../models/faculty_model.dart';
import '../../../screens/public/utils/public_link_utils.dart';
import '../utils/cloudinary_utils.dart';

class _MudarrisClassStats {
  final List<String> subjects;
  final List<String> batches;

  const _MudarrisClassStats({
    required this.subjects,
    required this.batches,
  });
}

/// Clean modern modal bottom sheet displaying a Mudarris / Scholar's full
/// profile, Subjects / Kitabs taught, Assigned Batches, Qualification / Bio,
/// and Contact Phone / WhatsApp actions.
class MudarrisProfileSheet extends StatefulWidget {
  final FacultyModel faculty;

  const MudarrisProfileSheet({
    super.key,
    required this.faculty,
  });

  static Future<void> show(
    BuildContext context, {
    required FacultyModel faculty,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MudarrisProfileSheet(faculty: faculty),
    );
  }

  @override
  State<MudarrisProfileSheet> createState() => _MudarrisProfileSheetState();
}

class _MudarrisProfileSheetState extends State<MudarrisProfileSheet> {
  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _emeraldMint = Color(0xFFE8F5E9);

  late final Future<_MudarrisClassStats> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = _loadMudarrisClasses();
  }

  String _normalizeTeacherName(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'\b(usthad|ustadh|sheikh|maulana|hafiz)\b\.?'), '')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _matchesFacultyName(String classTeacherName, String facultyName) {
    final cNorm = _normalizeTeacherName(classTeacherName);
    final fNorm = _normalizeTeacherName(facultyName);
    if (cNorm.isEmpty || fNorm.isEmpty) return false;
    return cNorm == fNorm || cNorm.contains(fNorm) || fNorm.contains(cNorm);
  }

  Future<_MudarrisClassStats> _loadMudarrisClasses() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection(AppConstants.classesCollection)
          .get();

      final subjects = <String>{};
      final batches = <String>{};

      for (final doc in snap.docs) {
        final cls = ClassModel.fromMap(doc.data(), doc.id);
        if (_matchesFacultyName(cls.teacherName, widget.faculty.name)) {
          final subj = cls.subject.trim().isNotEmpty
              ? cls.subject.trim()
              : cls.className.trim();
          if (subj.isNotEmpty) subjects.add(subj);

          if (cls.batchName.trim().isNotEmpty) {
            final label = cls.batchNumber.trim().isNotEmpty &&
                    !cls.batchName.contains(cls.batchNumber)
                ? '${cls.batchName.trim()} (${cls.batchNumber.trim()})'
                : cls.batchName.trim();
            batches.add(label);
          }
        }
      }

      // Include subjects extracted from specialization if no exact timetable match
      // or alongside timetable subjects for completeness.
      for (final part in _splitTopics(widget.faculty.specialization)) {
        subjects.add(part);
      }

      final sortedSubjects = subjects.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      final sortedBatches = batches.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      return _MudarrisClassStats(
        subjects: sortedSubjects,
        batches: sortedBatches,
      );
    } catch (_) {
      return _MudarrisClassStats(
        subjects: _splitTopics(widget.faculty.specialization),
        batches: const [],
      );
    }
  }

  List<String> _splitTopics(String raw) {
    if (raw.trim().isEmpty) return const [];
    return raw
        .split(RegExp(r'[,;\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String _initialsFor(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'\b(usthad|ustadh|sheikh|maulana|hafiz)\b\.?',
            caseSensitive: false), '')
        .trim();
    if (cleaned.isEmpty) return 'U';
    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return cleaned.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final faculty = widget.faculty;
    final hasPhoto =
        faculty.photoUrl != null && faculty.photoUrl!.trim().isNotEmpty;
    final contactPhone =
        faculty.phone.trim().isNotEmpty ? faculty.phone.trim() : AppConstants.contactPhone;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            margin: EdgeInsets.fromLTRB(12, 20, 12, 12 + bottomInset),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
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
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Top Profile Header
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 78,
                        height: 78,
                        decoration: BoxDecoration(
                          color: _emeraldMint,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _forestGreen.withValues(alpha: 0.25),
                            width: 2,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: hasPhoto
                              ? Image.network(
                                  optimizeCloudinaryUrl(faculty.photoUrl!, width: 300),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Center(
                                    child: Text(
                                      _initialsFor(faculty.name),
                                      style: GoogleFonts.outfit(
                                        fontSize: 26,
                                        fontWeight: FontWeight.bold,
                                        color: _forestGreen,
                                      ),
                                    ),
                                  ),
                                )
                              : Center(
                                  child: Text(
                                    _initialsFor(faculty.name),
                                    style: GoogleFonts.outfit(
                                      fontSize: 26,
                                      fontWeight: FontWeight.bold,
                                      color: _forestGreen,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _forestGreen,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    faculty.designation.isNotEmpty
                                        ? faculty.designation
                                        : 'Mudarris',
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _emeraldMint,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Dars Mudarris',
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: _forestGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    faculty.name,
                                    style: GoogleFonts.outfit(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textPrimary,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 18,
                                  color: _forestGreen,
                                ),
                              ],
                            ),
                            if (faculty.email.trim().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                faculty.email.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Qualification / Specialization Info
                  if (faculty.qualification.trim().isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _emeraldMint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.school_outlined,
                              size: 18,
                              color: _forestGreen,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'QUALIFICATION & CREDENTIALS',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textMuted,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  faculty.qualification.trim(),
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Subjects / Kitabs & Assigned Batches (live Firestore classes)
                  FutureBuilder<_MudarrisClassStats>(
                    future: _statsFuture,
                    builder: (context, snap) {
                      final stats = snap.data;
                      final subjects = stats?.subjects ??
                          _splitTopics(faculty.specialization);
                      final batches = stats?.batches ?? const <String>[];

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSectionTitle(
                            Icons.menu_book_rounded,
                            'Subjects / Kitabs Taught',
                          ),
                          const SizedBox(height: 8),
                          if (subjects.isEmpty)
                            Text(
                              'Subjects and Kitabs will be updated soon.',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: subjects
                                  .map(
                                    (s) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _emeraldMint,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: _forestGreen.withValues(alpha: 0.2),
                                        ),
                                      ),
                                      child: Text(
                                        s,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: _forestGreen,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          const SizedBox(height: 14),
                          _buildSectionTitle(
                            Icons.auto_awesome_motion_rounded,
                            'Assigned Batches',
                          ),
                          const SizedBox(height: 8),
                          if (snap.connectionState == ConnectionState.waiting)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 6),
                              child: LinearProgressIndicator(
                                minHeight: 3,
                                color: _forestGreen,
                                backgroundColor: _emeraldMint,
                              ),
                            )
                          else if (batches.isEmpty)
                            Text(
                              'Dars Academic Faculty',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: batches
                                  .map(
                                    (b) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppTheme.borderLight,
                                        ),
                                      ),
                                      child: Text(
                                        b,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // Experience / Bio
                  _buildSectionTitle(
                    Icons.person_pin_outlined,
                    'Scholarly Bio & Experience',
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: Text(
                      faculty.bio.trim().isNotEmpty
                          ? faculty.bio.trim()
                          : 'Experienced Mudarris mentoring students at Masjidul Fatah Integrated Dars in classical Islamic scholarship, character building (Sulook), and academic excellence.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        height: 1.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Contact Phone & WhatsApp Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              PublicLinkUtils.callPhone(context, contactPhone),
                          icon: const Icon(
                            Icons.phone_outlined,
                            size: 18,
                            color: _forestGreen,
                          ),
                          label: Text(
                            'Call Office',
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: _forestGreen,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: _forestGreen,
                              width: 1.4,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              PublicLinkUtils.openWhatsApp(context, contactPhone),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                          label: Text(
                            'WhatsApp',
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _forestGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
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
      ),
    );
  }

  Widget _buildSectionTitle(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 16, color: _forestGreen),
        const SizedBox(width: 6),
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 14.5,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}
