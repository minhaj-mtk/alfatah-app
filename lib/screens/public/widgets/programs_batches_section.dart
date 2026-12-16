import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../../../core/responsive_utils.dart';
import '../../../models/batch_model.dart';
import '../../../models/class_model.dart';
import 'public_batches_sheet.dart';

class ProgramsBatchesSection extends StatelessWidget {
  const ProgramsBatchesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(width);
    final isSmall = ResponsiveUtils.isSmallMobile(width);

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? 16 : (isMobile ? 20 : 40),
        vertical: isSmall ? 40 : 64,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ==================== HEADER PILL & TITLE ====================
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.mintAccent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppTheme.forestGreen.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.school_rounded,
                      size: 15,
                      color: AppTheme.forestGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'COMPREHENSIVE CURRICULUM',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.forestGreen,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Academic Programs & Batches',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: isSmall ? 26 : (isMobile ? 30 : 36),
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'المناهج الدراسية والدفعات المعتمدة',
                style: GoogleFonts.amiri(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.forestGreen,
                ),
              ),

              const SizedBox(height: 12),

              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Text(
                  'A synchronized dual-track syllabus intertwining classical Islamic texts (Kitabukal) with accredited high-school education, developing intellectual mastery and moral clarity.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppTheme.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),

              const SizedBox(height: 40),

              // ==================== CORE PILLAR CARDS ====================
              _buildCorePillarsGrid(isMobile),

              const SizedBox(height: 48),

              // ==================== FIRESTORE LIVE BATCHES SECTION ====================
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 4,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppTheme.forestGreen,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Active Enrollment Batches',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.mintAccent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'LIVE SYNC',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.forestGreen,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // StreamBuilder on Firestore batches collection
              StreamBuilder<QuerySnapshot>(
                stream: _safeStream(AppConstants.batchesCollection),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _buildBatchesLoadingShimmer();
                  }

                  List<BatchModel> batches = [];
                  if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                    batches = snapshot.data!.docs
                        .map((doc) => BatchModel.fromMap(
                              doc.data() as Map<String, dynamic>,
                              doc.id,
                            ))
                        .where((b) {
                          final status = b.status.trim().toLowerCase();
                          return status == 'active' || status.isEmpty;
                        })
                        .toList()
                      ..sort(
                        (a, b) => a.batchName
                            .toLowerCase()
                            .compareTo(b.batchName.toLowerCase()),
                      );
                  }

                  if (batches.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppTheme.softBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppTheme.forestGreen.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.groups_outlined,
                            color: AppTheme.forestGreen,
                            size: 30,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Batch details will be updated soon',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return _buildBatchesGrid(batches, isMobile);
                },
              ),

              const SizedBox(height: 48),

              // ==================== FIRESTORE LIVE SUBJECTS & CLASSES ====================
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 4,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppTheme.forestGreen,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Dars Kitabukal & Integrated Modules',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Daily Sessions',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // StreamBuilder on Firestore classes collection
              StreamBuilder<QuerySnapshot>(
                stream: _safeStream(AppConstants.classesCollection, 6),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _buildClassesLoadingShimmer();
                  }

                  List<ClassModel> classes = [];
                  if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                    classes = snapshot.data!.docs
                        .map((doc) => ClassModel.fromMap(
                              doc.data() as Map<String, dynamic>,
                              doc.id,
                            ))
                        .toList();
                  }

                  // Graceful fallback if classes collection is empty
                  if (classes.isEmpty) {
                    classes = _defaultClasses;
                  }

                  return _buildClassesList(classes);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Stream<QuerySnapshot>? _safeStream(String collectionName, [int? limit]) {
    try {
      Query query = FirebaseFirestore.instance.collection(collectionName);
      if (limit != null) {
        query = query.limit(limit);
      }
      return query.snapshots();
    } catch (_) {
      return null;
    }
  }

  Widget _buildCorePillarsGrid(bool isMobile) {
    const pillars = [
      _PillarItem(
        title: 'Islamic Da\'wa & Dars Kitabukal',
        arabicTitle: 'الدعوة والكتب الدرسية',
        description:
            'Comprehensive study of foundational texts including Alfia ibn Malik (Grammar), Zanjaan (Sarf), Fathul Mu\'een (Fiqh), Tafseer, and Hadith sciences.',
        icon: Icons.menu_book_rounded,
        badge: 'Traditional Dars',
        color: AppTheme.forestGreen,
      ),
      _PillarItem(
        title: 'School & High School Integration',
        arabicTitle: 'التعليم الأكاديمي العام',
        description:
            'Full secondary school academic syllabus (Mathematics, Natural Sciences, Social Studies, English) taught by dedicated qualified mentors.',
        icon: Icons.account_balance_rounded,
        badge: 'Accredited Board',
        color: Color(0xFF0F766E), // Teal
      ),
      _PillarItem(
        title: 'Language & Eloquence (Balagha)',
        arabicTitle: 'البلاغة واللغات المعاصرة',
        description:
            'Fluent mastery in Classical Arabic, English communication, Urdu, and Malayalam, cultivating articulate public speakers and thought leaders.',
        icon: Icons.record_voice_over_rounded,
        badge: 'Multilingual',
        color: Color(0xFF1E3A8A), // Navy
      ),
      _PillarItem(
        title: 'Spiritual Discipline & Tarbiyah',
        arabicTitle: 'التزكية والتربية الروحية',
        description:
            'Daily congregational prayers in the mosque, Adhkar, Tahajjud culture, ethics, and character mentorship under the watchful care of Usthadhs.',
        icon: Icons.spa_rounded,
        badge: 'Moral Excellence',
        color: Color(0xFF556C0A), // Olive
      ),
    ];

    if (isMobile) {
      return Column(
        children: pillars.map((p) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _PillarCard(item: p),
        )).toList(),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 900 ? 2 : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: crossAxisCount == 2 ? 1.7 : 2.0,
            crossAxisSpacing: 20,
            mainAxisSpacing: 20,
          ),
          itemCount: pillars.length,
          itemBuilder: (context, index) => _PillarCard(item: pillars[index]),
        );
      },
    );
  }

  Widget _buildBatchesGrid(List<BatchModel> batches, bool isMobile) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = constraints.maxWidth > 800 ? 3 : (constraints.maxWidth > 500 ? 2 : 1);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: count,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: count == 3 ? 1.25 : (count == 2 ? 1.4 : 1.75),
          ),
          itemCount: batches.length,
          itemBuilder: (context, index) {
            final batch = batches[index];
            return Material(
              color: AppTheme.softBg,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: () => PublicAcademicBatchesSheet.show(
                  context,
                  initialBatchId: batch.batchId,
                ),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppTheme.forestGreen.withValues(alpha: 0.16),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppTheme.forestGreen,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                batch.batchNumber.isNotEmpty ? batch.batchNumber : 'ACTIVE BATCH',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFA5D6A7)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF2E7D32),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Active',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF2E7D32),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        batch.batchName,
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        batch.courseName.isNotEmpty ? batch.courseName : 'Integrated Dars & Secondary Education',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Spacer(),
                      const Divider(height: 16, color: Color(0xFFE2E8F0)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'View Subjects & Timings',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.forestGreen,
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: AppTheme.forestGreen,
                          ),
                        ],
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

  Widget _buildClassesList(List<ClassModel> classes) {
    final sortedClasses = List<ClassModel>.from(classes)
      ..sort(ClassModel.compareByStartTime);
    return Column(
      children: sortedClasses.map((c) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.mintAccent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: AppTheme.forestGreen,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.className,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${c.subject} • ${c.teacherName.isNotEmpty ? c.teacherName : 'Lead Usthad'}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.softBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: Text(
                      c.dayDisplay,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.forestGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${c.startTime} - ${c.endTime}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildBatchesLoadingShimmer() {
    return Container(
      height: 140,
      decoration: BoxDecoration(
        color: AppTheme.softBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.forestGreen),
        ),
      ),
    );
  }

  Widget _buildClassesLoadingShimmer() {
    return Container(
      height: 100,
      decoration: BoxDecoration(
        color: AppTheme.softBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.forestGreen),
        ),
      ),
    );
  }

  static List<ClassModel> get _defaultClasses => [
        ClassModel(
          classId: 'c1',
          className: 'Alfia ibn Malik (Grammar Mastery)',
          subject: 'Nahw & Arabic Eloquence',
          teacherId: 't1',
          teacherName: 'Usthad Ahmad Shafi',
          batchId: 'b1',
          batchName: 'Senior Batch',
          batchNumber: 'Batch 9',
          startTime: '08:30 AM',
          endTime: '09:45 AM',
          day: 'Daily (Mon - Sat)',
          createdAt: DateTime.now(),
        ),
        ClassModel(
          classId: 'c2',
          className: 'Zanjaan & Tasreef Sciences',
          subject: 'Sarf (Morphology)',
          teacherId: 't2',
          teacherName: 'Usthad Abdurahman Faizy',
          batchId: 'b1',
          batchName: 'Batch 8',
          batchNumber: 'Batch 8',
          startTime: '10:00 AM',
          endTime: '11:15 AM',
          day: 'Daily',
          createdAt: DateTime.now(),
        ),
        ClassModel(
          classId: 'c3',
          className: 'High School Integrated Mathematics & Science',
          subject: 'General Academic Stream',
          teacherId: 't3',
          teacherName: 'Usthad Muhammad Ali Wafy',
          batchId: 'b2',
          batchName: 'Batch 8 & 9',
          batchNumber: 'Integrated',
          startTime: '01:30 PM',
          endTime: '03:30 PM',
          day: 'Weekdays',
          createdAt: DateTime.now(),
        ),
      ];
}

class _PillarItem {
  final String title;
  final String arabicTitle;
  final String description;
  final IconData icon;
  final String badge;
  final Color color;

  const _PillarItem({
    required this.title,
    required this.arabicTitle,
    required this.description,
    required this.icon,
    required this.badge,
    required this.color,
  });
}

class _PillarCard extends StatelessWidget {
  final _PillarItem item;

  const _PillarCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.softBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: item.color.withValues(alpha: 0.18),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: item.color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      item.arabicTitle,
                      style: GoogleFonts.amiri(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: item.color,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.badge,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: item.color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            item.description,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
