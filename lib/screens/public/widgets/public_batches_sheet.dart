import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/constants.dart';
import '../../../models/batch_model.dart';
import '../../../models/class_model.dart';
import '../../../providers/academic_provider.dart';
import '../utils/public_link_utils.dart';

/// Aggregated public-safe metadata for an academic batch (no private student data).
class PublicBatchSummary {
  final BatchModel batch;
  final List<String> teachers;
  final List<String> subjects;
  final int studentCount;
  final String timingsSummary;
  final List<ClassModel> classes;

  const PublicBatchSummary({
    required this.batch,
    required this.teachers,
    required this.subjects,
    required this.studentCount,
    required this.timingsSummary,
    required this.classes,
  });

  static String extractStartPortion(String raw) {
    final normalized = raw.replaceAll(RegExp(r'[\s\u00A0\u202F]+'), ' ').trim();
    if (normalized.isEmpty) return '';
    return normalized
        .split(RegExp(r'\s*(?:-|–|—|\bto\b)\s*', caseSensitive: false))
        .first
        .trim();
  }

  static String extractEndPortion(String rawStart, String rawEnd) {
    final endTrim = rawEnd.replaceAll(RegExp(r'[\s\u00A0\u202F]+'), ' ').trim();
    if (endTrim.isNotEmpty) return endTrim;
    final parts = rawStart
        .replaceAll(RegExp(r'[\s\u00A0\u202F]+'), ' ')
        .trim()
        .split(RegExp(r'\s*(?:-|–|—|\bto\b)\s*', caseSensitive: false));
    return parts.length > 1 ? parts.last.trim() : '';
  }

  static String formatClassTimeRange(ClassModel cls) {
    final start = extractStartPortion(cls.startTime);
    final end = extractEndPortion(cls.startTime, cls.endTime);
    if (start.isNotEmpty && end.isNotEmpty) {
      return '$start – $end';
    }
    if (cls.startTime.trim().isNotEmpty) return cls.startTime.trim();
    if (cls.endTime.trim().isNotEmpty) return cls.endTime.trim();
    return cls.dayDisplay.isNotEmpty ? cls.dayDisplay : 'Daily';
  }

  static List<String> _parseOptionalStringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    if (value is String && value.trim().isNotEmpty) {
      return value
          .split(RegExp(r'[,;|]'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return const [];
  }

  static int? _parseOptionalInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static PublicBatchSummary fromData({
    required BatchModel batch,
    Map<String, dynamic>? rawBatchData,
    required List<ClassModel> allClasses,
    required Map<String, int> studentCountsByKey,
  }) {
    final bId = batch.batchId.trim().toLowerCase();
    final bName = batch.batchName.trim().toLowerCase();
    final bNum = batch.batchNumber.trim().toLowerCase();

    final matched = allClasses.where((c) {
      final cId = c.batchId.trim().toLowerCase();
      final cName = c.batchName.trim().toLowerCase();
      final cNum = c.batchNumber.trim().toLowerCase();
      if (bId.isNotEmpty && cId == bId) return true;
      if (bName.isNotEmpty && cName == bName) return true;
      if (bNum.isNotEmpty && (cNum == bNum || cName == bNum)) return true;
      return false;
    }).toList()
      ..sort(ClassModel.compareByStartTime);

    final teacherSet = <String>{};
    final subjectSet = <String>{};
    for (final cls in matched) {
      final t = cls.teacherName.trim();
      if (t.isNotEmpty) teacherSet.add(t);
      final s = (cls.subject.isNotEmpty ? cls.subject : cls.className).trim();
      if (s.isNotEmpty) subjectSet.add(s);
    }

    if (rawBatchData != null) {
      teacherSet.addAll(
        _parseOptionalStringList(
          rawBatchData['teacherName'] ?? rawBatchData['teachers'],
        ),
      );
      subjectSet.addAll(
        _parseOptionalStringList(rawBatchData['subjects']),
      );
    }

    int count = 0;
    if (bId.isNotEmpty && studentCountsByKey.containsKey('id:$bId')) {
      count = studentCountsByKey['id:$bId']!;
    } else if (bName.isNotEmpty &&
        studentCountsByKey.containsKey('name:$bName')) {
      count = studentCountsByKey['name:$bName']!;
    } else if (bNum.isNotEmpty &&
        studentCountsByKey.containsKey('name:$bNum')) {
      count = studentCountsByKey['name:$bNum']!;
    } else if (rawBatchData != null) {
      count = _parseOptionalInt(
            rawBatchData['studentCount'] ??
                rawBatchData['totalStudents'] ??
                rawBatchData['studentsCount'],
          ) ??
          0;
    }

    String timingsSummary = '';
    if (matched.isNotEmpty) {
      if (matched.length == 1) {
        timingsSummary = formatClassTimeRange(matched.first);
      } else {
        final earliestStart = extractStartPortion(matched.first.startTime);
        String latestEnd = '';
        int latestMins = -1;
        for (final cls in matched) {
          final endCandidate = extractEndPortion(cls.startTime, cls.endTime);
          final mins = ClassModel.parseTimeToMinutes(endCandidate);
          if (mins < 9999 && mins >= latestMins) {
            latestMins = mins;
            latestEnd = endCandidate;
          }
        }
        if (earliestStart.isNotEmpty && latestEnd.isNotEmpty) {
          timingsSummary = '$earliestStart – $latestEnd';
        } else if (earliestStart.isNotEmpty) {
          timingsSummary = earliestStart;
        }
      }
    } else if (rawBatchData != null) {
      final rawTiming = (rawBatchData['timings'] ??
              rawBatchData['classTimings'] ??
              rawBatchData['timing'] ??
              '')
          .toString()
          .trim();
      if (rawTiming.isNotEmpty) timingsSummary = rawTiming;
    }
    if (timingsSummary.isEmpty &&
        (batch.startDate.isNotEmpty || batch.endDate.isNotEmpty)) {
      final range = [batch.startDate, batch.endDate]
          .where((s) => s.trim().isNotEmpty)
          .join(' – ');
      if (range.isNotEmpty) timingsSummary = range;
    }
    if (timingsSummary.isEmpty) {
      timingsSummary = 'Schedules updated on portal';
    }

    return PublicBatchSummary(
      batch: batch,
      teachers: teacherSet.toList(),
      subjects: subjectSet.toList(),
      studentCount: count,
      timingsSummary: timingsSummary,
      classes: matched,
    );
  }
}

/// Dedicated Academic Batches modal view showing live batch details,
/// assigned Mudarris, subjects/Kitabs, enrolled student count, and class timings.
class PublicAcademicBatchesSheet extends StatefulWidget {
  final String? initialBatchId;

  const PublicAcademicBatchesSheet({
    super.key,
    this.initialBatchId,
  });

  static Future<void> show(
    BuildContext context, {
    String? initialBatchId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PublicAcademicBatchesSheet(
        initialBatchId: initialBatchId,
      ),
    );
  }

  @override
  State<PublicAcademicBatchesSheet> createState() =>
      _PublicAcademicBatchesSheetState();
}

class _PublicAcademicBatchesSheetState
    extends State<PublicAcademicBatchesSheet> {
  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _batchesSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _classesSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _lookupSub;

  bool _isLoadingBatches = true;
  List<BatchModel> _batches = [];
  Map<String, Map<String, dynamic>> _rawBatchesById = {};
  List<ClassModel> _classes = [];
  Map<String, int> _lookupStudentCounts = {};
  String? _expandedBatchId;

  @override
  void initState() {
    super.initState();
    _expandedBatchId = widget.initialBatchId;
    _subscribeLiveStreams();
  }

  void _subscribeLiveStreams() {
    final db = FirebaseFirestore.instance;

    _batchesSub = db
        .collection(AppConstants.batchesCollection)
        .snapshots()
        .listen(
      (snap) {
        final rawMap = <String, Map<String, dynamic>>{};
        final parsed = <BatchModel>[];
        for (final doc in snap.docs) {
          final data = doc.data();
          rawMap[doc.id] = data;
          final batch = BatchModel.fromMap(data, doc.id);
          final status = batch.status.trim().toLowerCase();
          if (status == 'active' || status.isEmpty) {
            parsed.add(batch);
          }
        }
        parsed.sort(
          (a, b) => a.batchName
              .toLowerCase()
              .compareTo(b.batchName.toLowerCase()),
        );
        if (mounted) {
          setState(() {
            _batches = parsed;
            _rawBatchesById = rawMap;
            _isLoadingBatches = false;
          });
        }
      },
      onError: (_) {
        if (mounted) {
          setState(() => _isLoadingBatches = false);
        }
      },
    );

    _classesSub = db
        .collection(AppConstants.classesCollection)
        .snapshots()
        .listen(
      (snap) {
        final parsed = snap.docs
            .map((doc) => ClassModel.fromMap(doc.data(), doc.id))
            .toList()
          ..sort(ClassModel.compareByStartTime);
        if (mounted) {
          setState(() => _classes = parsed);
        }
      },
      onError: (_) {
        // Fallback silently if rules restrict unauthenticated classes reads.
      },
    );

    _lookupSub = db
        .collection(AppConstants.studentLookupCollection)
        .where('active', isEqualTo: true)
        .snapshots()
        .listen(
      (snap) {
        final counts = <String, int>{};
        for (final doc in snap.docs) {
          final data = doc.data();
          final bName = (data['batchName'] ?? '').toString().trim().toLowerCase();
          if (bName.isNotEmpty) {
            final key = 'name:$bName';
            counts[key] = (counts[key] ?? 0) + 1;
          }
        }
        if (mounted) {
          setState(() => _lookupStudentCounts = counts);
        }
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _batchesSub?.cancel();
    _classesSub?.cancel();
    _lookupSub?.cancel();
    super.dispose();
  }

  Map<String, int> _resolveEffectiveStudentCounts(
    AcademicProvider academic,
  ) {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.isAnonymous && academic.students.isNotEmpty) {
      final counts = <String, int>{};
      for (final st in academic.students) {
        final bId = st.batchId.trim().toLowerCase();
        final bName = st.batchName.trim().toLowerCase();
        if (bId.isNotEmpty) {
          counts['id:$bId'] = (counts['id:$bId'] ?? 0) + 1;
        }
        if (bName.isNotEmpty) {
          counts['name:$bName'] = (counts['name:$bName'] ?? 0) + 1;
        }
      }
      if (counts.isNotEmpty) return counts;
    }
    return _lookupStudentCounts;
  }

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);
    final effectiveBatches = _batches.isNotEmpty
        ? _batches
        : (academic.batches
            .where((b) {
              final s = b.status.trim().toLowerCase();
              return s == 'active' || s.isEmpty;
            })
            .toList()
          ..sort(
            (a, b) =>
                a.batchName.toLowerCase().compareTo(b.batchName.toLowerCase()),
          ));
    final effectiveClasses =
        _classes.isNotEmpty ? _classes : academic.classes;
    final effectiveCounts = _resolveEffectiveStudentCounts(academic);

    final media = MediaQuery.of(context);
    final isWide = media.size.width >= 680;
    final maxHeight = media.size.height * 0.88;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isWide ? 680 : double.infinity,
          maxHeight: maxHeight,
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAF7),
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle & Sheet Header
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(18, 10, 12, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: _mintBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.groups_rounded,
                              color: _forestGreen,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Academic Batches',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  effectiveBatches.isEmpty
                                      ? 'Dars cohorts, Mudarris & schedule overview'
                                      : '${effectiveBatches.length} active ${effectiveBatches.length == 1 ? 'batch' : 'batches'} • Dars & Academy',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                            tooltip: 'Close',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // Body
                Flexible(
                  child: _isLoadingBatches && effectiveBatches.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: _forestGreen,
                              strokeWidth: 2.5,
                            ),
                          ),
                        )
                      : effectiveBatches.isEmpty
                          ? _buildEmptyState(context)
                          : ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                              itemCount: effectiveBatches.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final batch = effectiveBatches[index];
                                final summary = PublicBatchSummary.fromData(
                                  batch: batch,
                                  rawBatchData:
                                      _rawBatchesById[batch.batchId],
                                  allClasses: effectiveClasses,
                                  studentCountsByKey: effectiveCounts,
                                );
                                final isExpanded =
                                    _expandedBatchId == batch.batchId;
                                return _PublicBatchDetailCard(
                                  summary: summary,
                                  isExpanded: isExpanded,
                                  onToggleExpand: summary.classes.isEmpty
                                      ? null
                                      : () {
                                          setState(() {
                                            _expandedBatchId = isExpanded
                                                ? null
                                                : batch.batchId;
                                          });
                                        },
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: _mintBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.groups_outlined,
                color: _forestGreen,
                size: 32,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Batch details will be updated soon',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Contact our campus office via WhatsApp for admissions and upcoming batch allocations.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: const Color(0xFF64748B),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                PublicLinkUtils.openWhatsApp(context);
              },
              icon: const Icon(Icons.chat_rounded, size: 17),
              label: const Text('Admissions Inquiry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _forestGreen,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PublicBatchDetailCard extends StatelessWidget {
  final PublicBatchSummary summary;
  final bool isExpanded;
  final VoidCallback? onToggleExpand;

  const _PublicBatchDetailCard({
    required this.summary,
    required this.isExpanded,
    this.onToggleExpand,
  });

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  @override
  Widget build(BuildContext context) {
    final batch = summary.batch;
    final teacherText = summary.teachers.isNotEmpty
        ? summary.teachers.join(', ')
        : 'Esteemed Dars Faculty';
    final subjectsText = summary.subjects.isNotEmpty
        ? summary.subjects.join(' • ')
        : (batch.courseName.isNotEmpty
            ? batch.courseName
            : 'Integrated Dars & Academy Curriculum');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Icon + Batch Name + Course + Count / Status Pill
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _mintBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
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
                        batch.batchName.isNotEmpty
                            ? batch.batchName
                            : (batch.batchNumber.isNotEmpty
                                ? batch.batchNumber
                                : 'Dars Batch'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      if (batch.courseName.isNotEmpty ||
                          batch.batchNumber.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (batch.batchNumber.isNotEmpty)
                              'Code: ${batch.batchNumber}',
                            if (batch.courseName.isNotEmpty) batch.courseName,
                          ].join(' • '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _mintBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.people_alt_rounded,
                        size: 13,
                        color: _forestGreen,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${summary.studentCount} ${summary.studentCount == 1 ? 'Student' : 'Students'}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _forestGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 12),

            // Assigned Mudarris
            _buildMetaRow(
              icon: Icons.supervised_user_circle_outlined,
              label: 'Mudarris / Faculty',
              value: teacherText,
            ),
            const SizedBox(height: 8),

            // Subjects / Kitabs
            _buildMetaRow(
              icon: Icons.menu_book_rounded,
              label: 'Subjects / Kitabs',
              value: subjectsText,
            ),
            const SizedBox(height: 8),

            // Class Timings Summary
            _buildMetaRow(
              icon: Icons.schedule_rounded,
              label: 'Class Timings',
              value: summary.classes.isNotEmpty
                  ? '${summary.timingsSummary} (${summary.classes.length} ${summary.classes.length == 1 ? 'class' : 'classes'})'
                  : summary.timingsSummary,
            ),

            if (onToggleExpand != null) ...[
              const SizedBox(height: 10),
              InkWell(
                onTap: onToggleExpand,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAF7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          isExpanded
                              ? 'Hide Timetable & Subject Details'
                              : 'View Full Timetable (${summary.classes.length} ${summary.classes.length == 1 ? 'Subject' : 'Subjects'})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _forestGreen,
                          ),
                        ),
                      ),
                      Icon(
                        isExpanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 18,
                        color: _forestGreen,
                      ),
                    ],
                  ),
                ),
              ),
              if (isExpanded) ...[
                const SizedBox(height: 10),
                ...summary.classes.map((cls) {
                  final subTitle =
                      cls.subject.isNotEmpty ? cls.subject : cls.className;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCFBF7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFEAEFEA)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        if (cls.teacherName.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            cls.teacherName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (cls.dayDisplay.isNotEmpty)
                              _buildSmallPill(
                                Icons.calendar_today_rounded,
                                cls.dayDisplay,
                              ),
                            _buildSmallPill(
                              Icons.access_time_rounded,
                              PublicBatchSummary.formatClassTimeRange(cls),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMetaRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 15, color: _forestGreen),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF0F172A),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSmallPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _mintBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: _forestGreen),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _forestGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
