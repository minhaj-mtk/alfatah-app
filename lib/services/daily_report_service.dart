import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants.dart';
import '../models/student_daily_report_model.dart';
import '../models/student_weekly_sulook_model.dart';

/// Thrown when attempting to create a duplicate Daily or Weekly Sulook report
/// for a student that already has a report logged for the same date/week.
class DuplicateReportException implements Exception {
  final String message;
  const DuplicateReportException(this.message);

  @override
  String toString() => message;
}

/// Firestore CRUD service for `student_daily_reports` and `student_weekly_sulook`.
class DailyReportService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _dailyCollection =>
      _db.collection(AppConstants.studentDailyReportsCollection);

  CollectionReference<Map<String, dynamic>> get _weeklyCollection =>
      _db.collection(AppConstants.studentWeeklySulookCollection);

  List<StudentDailyReportModel> _parseDailyDocs(
    QuerySnapshot<Map<String, dynamic>> snapshot, {
    String? date,
    String? batchId,
    String? studentId,
  }) {
    final list = snapshot.docs
        .map((doc) => StudentDailyReportModel.fromFirestore(doc))
        .where((r) {
      if (date != null && date.isNotEmpty && r.date != date) return false;
      if (batchId != null && batchId.isNotEmpty && r.batchId != batchId) {
        return false;
      }
      if (studentId != null &&
          studentId.isNotEmpty &&
          r.studentId != studentId) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final dateCmp = b.date.compareTo(a.date);
        if (dateCmp != 0) return dateCmp;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return list;
  }

  /// Real-time stream of daily activity reports ordered newest date/update first.
  ///
  /// When [studentId] is supplied, applies a Firestore equality filter so
  /// students only query their own documents under `firestore.rules`.
  Stream<List<StudentDailyReportModel>> streamDailyReports({
    String? date,
    String? batchId,
    String? studentId,
  }) {
    Query<Map<String, dynamic>> query = _dailyCollection;
    if (studentId != null && studentId.isNotEmpty) {
      query = query.where('studentId', isEqualTo: studentId);
    } else if (date != null && date.isNotEmpty) {
      query = query.where('date', isEqualTo: date);
    } else if (batchId != null && batchId.isNotEmpty) {
      query = query.where('batchId', isEqualTo: batchId);
    }

    return query.snapshots().map(
          (snapshot) => _parseDailyDocs(
            snapshot,
            date: date,
            batchId: batchId,
            studentId: studentId,
          ),
        );
  }

  /// One-shot fetch of all daily reports recorded for [studentId].
  Future<List<StudentDailyReportModel>> fetchDailyReportsForStudent(
    String studentId,
  ) async {
    if (studentId.trim().isEmpty) return const [];
    final snap =
        await _dailyCollection.where('studentId', isEqualTo: studentId).get();
    return _parseDailyDocs(snap, studentId: studentId);
  }

  /// Creates, merges new sections into, or updates a daily report document in Firestore.
  ///
  /// Uses deterministic doc ID `${studentId}_${date}`. When creating/completing
  /// from new entry (`!allowUpdate && previousDocId == null`):
  /// - If no document exists yet, creates it with only the submitted sections.
  /// - If a partial document exists, verifies NONE of the incoming sections are
  ///   already recorded (throwing [DuplicateReportException] on section lock
  ///   conflict) and merges only the newly submitted sections without overwriting
  ///   previously recorded fields.
  Future<String> saveDailyReport(
    StudentDailyReportModel report, {
    String? previousDocId,
    bool allowUpdate = false,
  }) async {
    final docId = StudentDailyReportModel.buildDocId(
      report.date,
      report.studentId,
    );
    final legacyDocId = StudentDailyReportModel.buildLegacyDocId(
      report.date,
      report.studentId,
    );
    final ref = _dailyCollection.doc(docId);
    final existingCanonical = await ref.get();

    final isEditing = allowUpdate ||
        (previousDocId != null && previousDocId.trim().isNotEmpty);

    if (!isEditing) {
      DocumentSnapshot<Map<String, dynamic>>? existingSnap;
      if (existingCanonical.exists) {
        existingSnap = existingCanonical;
      } else {
        if (legacyDocId != docId) {
          final legacySnap = await _dailyCollection.doc(legacyDocId).get();
          if (legacySnap.exists) existingSnap = legacySnap;
        }
        if (existingSnap == null) {
          final existingByStudent = await _dailyCollection
              .where('studentId', isEqualTo: report.studentId)
              .get();
          for (final doc in existingByStudent.docs) {
            if ((doc.data()['date'] ?? '').toString().trim() ==
                report.date.trim()) {
              existingSnap = doc;
              break;
            }
          }
        }
      }

      if (existingSnap != null && existingSnap.exists) {
        final existingModel =
            StudentDailyReportModel.fromFirestore(existingSnap);
        if (existingModel.isComplete) {
          throw DuplicateReportException(
            'Daily report already submitted for ${report.studentName} on ${report.date}.',
          );
        }

        for (final sec in DailyReportSection.values) {
          final incomingRecorded = report.hasSectionRecorded(sec) ||
              (sec == DailyReportSection.classPerformance &&
                  report.hasAnyClassMarks);
          if (incomingRecorded && existingModel.hasSectionRecorded(sec)) {
            throw DuplicateReportException(
              '${sec.label} is already recorded for ${report.studentName} on ${report.date}.',
            );
          }
        }

        final merged = existingModel.mergeNewSections(report).copyWith(id: docId);
        await ref.set(
          merged.toMap(forCreation: !existingCanonical.exists),
          SetOptions(merge: true),
        );
        if (existingSnap.id != docId) {
          await _dailyCollection.doc(existingSnap.id).delete();
        }
        return docId;
      }

      final toCreate = report.copyWith(id: docId);
      await ref.set(
        toCreate.toMap(forCreation: true),
        SetOptions(merge: true),
      );
      return docId;
    }

    final toSave = report.copyWith(id: docId);

    await ref.set(
      toSave.toMap(
        forCreation: !existingCanonical.exists,
        includeEmptyRemarks: true,
        deleteNullSections: true,
      ),
      SetOptions(merge: true),
    );

    if (previousDocId != null &&
        previousDocId.isNotEmpty &&
        previousDocId != docId) {
      await _dailyCollection.doc(previousDocId).delete();
    }
    return docId;
  }

  /// Batch-saves new section entries for multiple students on the same date,
  /// preserving section-lock duplicate checks and merging cleanly with existing
  /// partial documents.
  Future<({int savedCount, List<String> skippedDuplicates})>
      saveDailyReportsBatch(List<StudentDailyReportModel> reports) async {
    if (reports.isEmpty) {
      return (savedCount: 0, skippedDuplicates: const <String>[]);
    }

    var savedCount = 0;
    final skippedDuplicates = <String>[];

    const chunkSize = 8;
    for (var i = 0; i < reports.length; i += chunkSize) {
      final end = (i + chunkSize).clamp(0, reports.length);
      final chunk = reports.sublist(i, end);
      await Future.wait(
        chunk.map((report) async {
          try {
            await saveDailyReport(report);
            savedCount++;
          } on DuplicateReportException {
            skippedDuplicates.add(report.studentName);
          }
        }),
      );
    }

    return (savedCount: savedCount, skippedDuplicates: skippedDuplicates);
  }

  /// Deletes a daily report by document ID.
  Future<void> deleteDailyReport(String reportId) async {
    await _dailyCollection.doc(reportId).delete();
  }

  List<StudentWeeklySulookModel> _parseWeeklyDocs(
    QuerySnapshot<Map<String, dynamic>> snapshot, {
    String? weekEndDate,
    String? batchId,
    String? studentId,
  }) {
    final list = snapshot.docs
        .map((doc) => StudentWeeklySulookModel.fromFirestore(doc))
        .where((r) {
      if (weekEndDate != null &&
          weekEndDate.isNotEmpty &&
          r.weekEndDate != weekEndDate) {
        return false;
      }
      if (batchId != null && batchId.isNotEmpty && r.batchId != batchId) {
        return false;
      }
      if (studentId != null &&
          studentId.isNotEmpty &&
          r.studentId != studentId) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final weekCmp = b.weekEndDate.compareTo(a.weekEndDate);
        if (weekCmp != 0) return weekCmp;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return list;
  }

  /// Real-time stream of weekly Sulook evaluations ordered newest week/update first.
  ///
  /// When [studentId] is supplied, applies a Firestore equality filter so
  /// students only query their own documents under `firestore.rules`.
  Stream<List<StudentWeeklySulookModel>> streamWeeklySulookReports({
    String? weekEndDate,
    String? batchId,
    String? studentId,
  }) {
    Query<Map<String, dynamic>> query = _weeklyCollection;
    if (studentId != null && studentId.isNotEmpty) {
      query = query.where('studentId', isEqualTo: studentId);
    } else if (weekEndDate != null && weekEndDate.isNotEmpty) {
      query = query.where('weekEndDate', isEqualTo: weekEndDate);
    } else if (batchId != null && batchId.isNotEmpty) {
      query = query.where('batchId', isEqualTo: batchId);
    }

    return query.snapshots().map(
          (snapshot) => _parseWeeklyDocs(
            snapshot,
            weekEndDate: weekEndDate,
            batchId: batchId,
            studentId: studentId,
          ),
        );
  }

  /// One-shot fetch of all weekly Sulook evaluations recorded for [studentId].
  Future<List<StudentWeeklySulookModel>> fetchWeeklySulookForStudent(
    String studentId,
  ) async {
    if (studentId.trim().isEmpty) return const [];
    final snap = await _weeklyCollection
        .where('studentId', isEqualTo: studentId)
        .get();
    return _parseWeeklyDocs(snap, studentId: studentId);
  }

  /// Creates or updates a weekly Sulook evaluation in Firestore.
  ///
  /// Uses deterministic doc ID `${studentId}_${weekEndDate}`. When creating
  /// a new evaluation (`!allowUpdate && previousDocId == null`), verifies no
  /// duplicate evaluation already exists for that student and week.
  Future<String> saveWeeklySulook(
    StudentWeeklySulookModel report, {
    String? previousDocId,
    bool allowUpdate = false,
  }) async {
    final docId = StudentWeeklySulookModel.buildDocId(
      report.weekEndDate,
      report.studentId,
    );
    final legacyDocId = StudentWeeklySulookModel.buildLegacyDocId(
      report.weekEndDate,
      report.studentId,
    );
    final ref = _weeklyCollection.doc(docId);
    final existingCanonical = await ref.get();

    final isEditing = allowUpdate ||
        (previousDocId != null && previousDocId.trim().isNotEmpty);

    if (!isEditing) {
      if (existingCanonical.exists) {
        throw DuplicateReportException(
          'Weekly Sulook already submitted for ${report.studentName}.',
        );
      }
      if (legacyDocId != docId) {
        final legacySnap = await _weeklyCollection.doc(legacyDocId).get();
        if (legacySnap.exists) {
          throw DuplicateReportException(
            'Weekly Sulook already submitted for ${report.studentName}.',
          );
        }
      }
      final existingByStudent = await _weeklyCollection
          .where('studentId', isEqualTo: report.studentId)
          .get();
      final hasDuplicateWeek = existingByStudent.docs.any(
        (d) =>
            (d.data()['weekEndDate'] ?? '').toString().trim() ==
            report.weekEndDate.trim(),
      );
      if (hasDuplicateWeek) {
        throw DuplicateReportException(
          'Weekly Sulook already submitted for ${report.studentName}.',
        );
      }
    }

    final toSave = report.copyWith(id: docId);

    await ref.set(
      toSave.toMap(forCreation: !existingCanonical.exists),
      SetOptions(merge: true),
    );

    if (previousDocId != null &&
        previousDocId.isNotEmpty &&
        previousDocId != docId) {
      await _weeklyCollection.doc(previousDocId).delete();
    }
    return docId;
  }

  /// Deletes a weekly Sulook evaluation by document ID.
  Future<void> deleteWeeklySulook(String reportId) async {
    await _weeklyCollection.doc(reportId).delete();
  }
}
