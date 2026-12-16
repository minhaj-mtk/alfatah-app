import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants.dart';
import '../models/mark_model.dart';

class MarkService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference get _marksCollection =>
      _db.collection(AppConstants.marksCollection);

  /// Stream of all marks (for Admin inspection & reports)
  Stream<List<MarkModel>> getAllMarksStream() {
    return _marksCollection
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => MarkModel.fromFirestore(doc)).toList());
  }

  /// Stream of marks for a specific class with optional subject and examType filters
  Stream<List<MarkModel>> getClassMarksStream({
    required String classId,
    String? subject,
    String? examType,
  }) {
    Query query = _marksCollection.where('classId', isEqualTo: classId);

    if (subject != null && subject.isNotEmpty && subject != 'All') {
      query = query.where('subject', isEqualTo: subject);
    }
    if (examType != null && examType.isNotEmpty && examType != 'All') {
      query = query.where('examType', isEqualTo: examType);
    }

    return query.snapshots().map((snapshot) =>
        snapshot.docs.map((doc) => MarkModel.fromFirestore(doc)).toList());
  }

  /// One-time fetch of existing marks for a class, subject, and examType
  Future<List<MarkModel>> fetchMarksForClassAndExam({
    required String classId,
    required String subject,
    required String examType,
  }) async {
    Query query = _marksCollection
        .where('classId', isEqualTo: classId)
        .where('subject', isEqualTo: subject)
        .where('examType', isEqualTo: examType);

    final snapshot = await query.get();
    return snapshot.docs.map((doc) => MarkModel.fromFirestore(doc)).toList();
  }

  /// Save marks for an entire class/batch using Firestore WriteBatch (chunks of 450 to respect Firestore limits)
  Future<void> saveBatchMarks(List<MarkModel> marks) async {
    if (marks.isEmpty) return;

    // Firestore batch limit is 500 operations
    const int batchSize = 450;
    for (int i = 0; i < marks.length; i += batchSize) {
      final chunk = marks.sublist(
        i,
        i + batchSize > marks.length ? marks.length : i + batchSize,
      );

      final WriteBatch batch = _db.batch();

      for (final mark in chunk) {
        // Use deterministic markId if not provided or empty
        final docId = mark.markId.isNotEmpty
            ? mark.markId
            : MarkModel.generateMarkId(
                classId: mark.classId.isNotEmpty ? mark.classId : mark.batch,
                studentId: mark.studentId,
                subject: mark.subject,
                examType: mark.examName.isNotEmpty ? mark.examName : mark.examType,
              );

        final docRef = _marksCollection.doc(docId);
        batch.set(docRef, mark.toFirestore(), SetOptions(merge: true));
      }

      await batch.commit();
    }
  }

  /// Save or update a single student mark
  Future<void> saveOrUpdateMark(MarkModel mark) async {
    final String docId;
    if (mark.markId.isNotEmpty) {
      docId = mark.markId;
    } else if (mark.isExternal) {
      final cleanExam = mark.examName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
      docId = '${mark.studentId}_ext_$cleanExam';
    } else {
      docId = MarkModel.generateMarkId(
        classId: mark.classId.isNotEmpty ? mark.classId : mark.batch,
        studentId: mark.studentId,
        subject: mark.subject,
        examType: mark.examName.isNotEmpty ? mark.examName : mark.examType,
      );
    }

    await _marksCollection.doc(docId).set(mark.toFirestore(), SetOptions(merge: true));
  }

  /// Stream of all marks for a specific student
  Stream<List<MarkModel>> getStudentMarksStream(String studentId) {
    return _marksCollection
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => MarkModel.fromFirestore(doc)).toList());
  }

  /// One-shot fetch of all saved marks for [studentId], newest exam date first.
  Future<List<MarkModel>> fetchStudentMarks(String studentId) async {
    if (studentId.trim().isEmpty) return const [];
    final snapshot = await _marksCollection
        .where('studentId', isEqualTo: studentId)
        .get();
    final marks = snapshot.docs
        .map((doc) => MarkModel.fromFirestore(doc))
        .toList()
      ..sort((a, b) => b.examDate.compareTo(a.examDate));
    return marks;
  }

  /// Stream of external & board qualifications for a specific student
  Stream<List<MarkModel>> getStudentExternalMarksStream(String studentId) {
    return _marksCollection
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MarkModel.fromFirestore(doc))
            .where((m) => !m.isInternalExam)
            .toList());
  }

  /// Stream of regular internal examination marks for a specific student
  Stream<List<MarkModel>> getStudentInternalMarksStream(String studentId) {
    return _marksCollection
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MarkModel.fromFirestore(doc))
            .where((m) => m.isInternalExam)
            .toList());
  }

  /// Fetch a single student's mark for a specific subject and examination
  Future<MarkModel?> fetchSingleStudentMark({
    required String studentId,
    required String subject,
    required String examName,
  }) async {
    try {
      final snapshot = await _marksCollection
          .where('studentId', isEqualTo: studentId)
          .where('subject', isEqualTo: subject)
          .get();

      final matches = snapshot.docs
          .map((doc) => MarkModel.fromFirestore(doc))
          .where((m) =>
              m.examName.toLowerCase() == examName.toLowerCase() ||
              m.examType.toLowerCase() == examName.toLowerCase())
          .toList();

      return matches.isNotEmpty ? matches.first : null;
    } catch (e) {
      return null;
    }
  }

  /// Fetch a single mark record by doc ID
  Future<MarkModel?> getMarkById(String markId) async {
    if (markId.isEmpty) return null;
    try {
      final doc = await _marksCollection.doc(markId).get();
      if (!doc.exists) return null;
      return MarkModel.fromFirestore(doc);
    } catch (e) {
      return null;
    }
  }

  /// Alias for saveBatchMarks
  Future<void> batchSaveMarks(List<MarkModel> marks) => saveBatchMarks(marks);

  /// Delete a single mark record
  Future<void> deleteMark(String markId) async {
    if (markId.isEmpty) return;
    await _marksCollection.doc(markId).delete();
  }

  /// Batch delete marks
  Future<void> deleteMarksBatch(List<String> markIds) async {
    if (markIds.isEmpty) return;

    const int batchSize = 450;
    for (int i = 0; i < markIds.length; i += batchSize) {
      final chunk = markIds.sublist(
        i,
        i + batchSize > markIds.length ? markIds.length : i + batchSize,
      );

      final WriteBatch batch = _db.batch();
      for (final id in chunk) {
        batch.delete(_marksCollection.doc(id));
      }
      await batch.commit();
    }
  }
}
