import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants.dart';
import '../models/student_model.dart';
import '../models/student_project_model.dart';

/// Firestore CRUD & tracking service for `student_projects`.
class ProjectService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _projectsCollection =>
      _db.collection(AppConstants.studentProjectsCollection);

  List<StudentProjectModel> _parseDocs(
    QuerySnapshot<Map<String, dynamic>> snapshot, {
    String? batchId,
    String? studentId,
    String? projectGroupId,
  }) {
    final list = snapshot.docs
        .map((doc) => StudentProjectModel.fromFirestore(doc))
        .where((p) {
      if (batchId != null && batchId.isNotEmpty && p.batchId != batchId) {
        return false;
      }
      if (studentId != null &&
          studentId.isNotEmpty &&
          p.studentId != studentId) {
        return false;
      }
      if (projectGroupId != null &&
          projectGroupId.isNotEmpty &&
          p.projectGroupId != projectGroupId) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final assignedCmp = b.assignedDate.compareTo(a.assignedDate);
        if (assignedCmp != 0) return assignedCmp;
        final createdCmp = b.createdAt.compareTo(a.createdAt);
        if (createdCmp != 0) return createdCmp;
        return StudentProjectModel.compareByRollThenName(a, b);
      });
    return list;
  }

  /// Streams assigned student projects in real time, newest assigned first.
  Stream<List<StudentProjectModel>> streamProjects({
    String? batchId,
    String? studentId,
    String? projectGroupId,
  }) {
    Query<Map<String, dynamic>> query = _projectsCollection;
    if (studentId != null && studentId.isNotEmpty) {
      query = query.where('studentId', isEqualTo: studentId);
    } else if (projectGroupId != null && projectGroupId.isNotEmpty) {
      query = query.where('projectGroupId', isEqualTo: projectGroupId);
    } else if (batchId != null && batchId.isNotEmpty) {
      query = query.where('batchId', isEqualTo: batchId);
    }

    return query.snapshots().map(
          (snap) => _parseDocs(
            snap,
            batchId: batchId,
            studentId: studentId,
            projectGroupId: projectGroupId,
          ),
        );
  }

  /// One-shot fetch of all projects assigned to [studentId].
  Future<List<StudentProjectModel>> fetchProjectsForStudent(
    String studentId,
  ) async {
    final trimmed = studentId.trim();
    if (trimmed.isEmpty) return const [];
    final snap =
        await _projectsCollection.where('studentId', isEqualTo: trimmed).get();
    return _parseDocs(snap, studentId: trimmed);
  }

  /// Assigns a new project to an entire batch (`students` list) or a single
  /// student using chunked WriteBatches.
  Future<String> assignProject({
    required String projectName,
    required String taskDescription,
    required String assignedDate,
    required String dueDate,
    required double maxMarks,
    required String targetType, // 'batch' | 'student'
    required List<StudentModel> targetStudents,
    required String assignedByUid,
    required String assignedByName,
    required String assignedByRole,
  }) async {
    if (targetStudents.isEmpty) {
      throw Exception('Please select at least one active student.');
    }

    final cleanName = projectName.trim();
    final groupId = StudentProjectModel.generateGroupId(cleanName);

    const chunkSize = 400;
    for (var i = 0; i < targetStudents.length; i += chunkSize) {
      final chunk = targetStudents.sublist(
        i,
        (i + chunkSize) > targetStudents.length
            ? targetStudents.length
            : (i + chunkSize),
      );
      final batch = _db.batch();
      for (final student in chunk) {
        final docId =
            StudentProjectModel.buildDocId(groupId, student.studentId);
        final model = StudentProjectModel(
          id: docId,
          projectGroupId: groupId,
          projectName: cleanName,
          taskDescription: taskDescription.trim(),
          studentId: student.studentId,
          studentName: student.name,
          rollNumber: student.rollNumber,
          batchId: student.batchId,
          batchName: student.batchName,
          targetType: targetType,
          assignedDate: assignedDate,
          dueDate: dueDate,
          maxMarks: maxMarks,
          status: StudentProjectModel.statusPending,
          assignedByUid: assignedByUid,
          assignedByName: assignedByName,
          assignedByRole: assignedByRole,
        );
        batch.set(
          _projectsCollection.doc(docId),
          model.toMap(
            includeCreatedTimestamp: true,
            updateServerTimestamp: true,
          ),
        );
      }
      await batch.commit();
    }

    return groupId;
  }

  /// Updates shared metadata (name, instructions, dates, max marks) across one
  /// or more student project records.
  Future<void> updateProjectDetails({
    required Iterable<String> projectDocIds,
    required String projectName,
    required String taskDescription,
    required String assignedDate,
    required String dueDate,
    required double maxMarks,
  }) async {
    final ids =
        projectDocIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (ids.isEmpty) return;

    const chunkSize = 400;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final chunk = ids.sublist(
        i,
        (i + chunkSize) > ids.length ? ids.length : (i + chunkSize),
      );
      final batch = _db.batch();
      for (final id in chunk) {
        batch.update(_projectsCollection.doc(id), {
          'projectName': projectName.trim(),
          'taskDescription': taskDescription.trim(),
          'assignedDate': assignedDate,
          'dueDate': dueDate,
          'maxMarks': maxMarks,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  /// Student or Staff marks an assigned project as Submitted (recording submission
  /// date and optional submission note). Keeps existing marks if already evaluated.
  Future<void> markAsSubmitted({
    required StudentProjectModel project,
    String submissionNote = '',
    String? submittedDate,
  }) async {
    final cleanDate = (submittedDate != null && submittedDate.trim().isNotEmpty)
        ? submittedDate.trim()
        : StudentProjectModel.formatDateKey(DateTime.now());
    final cleanNote = submissionNote.trim();

    await _projectsCollection.doc(project.id).update({
      'status': project.isEvaluated
          ? StudentProjectModel.statusEvaluated
          : StudentProjectModel.statusSubmitted,
      'submittedDate': project.submittedDate.trim().isNotEmpty
          ? project.submittedDate
          : cleanDate,
      if (cleanNote.isNotEmpty) 'submissionNote': cleanNote,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Staff records evaluation marks, status (`Submitted` / `Evaluated`),
  /// submission date, and feedback remarks for a student's project.
  Future<void> evaluateProject({
    required StudentProjectModel project,
    required String status,
    double? marksObtained,
    required double maxMarks,
    String? submittedDate,
    String remarks = '',
    required String evaluatedByUid,
    required String evaluatedByName,
  }) async {
    final normalizedStatus = StudentProjectModel.normalizeStatus(status);
    final effectiveSubmittedDate = normalizedStatus ==
            StudentProjectModel.statusPending
        ? ''
        : ((submittedDate != null && submittedDate.trim().isNotEmpty)
            ? submittedDate.trim()
            : (project.submittedDate.trim().isNotEmpty
                ? project.submittedDate
                : StudentProjectModel.formatDateKey(DateTime.now())));

    final payload = <String, dynamic>{
      'status': normalizedStatus,
      'submittedDate': effectiveSubmittedDate,
      'maxMarks': maxMarks,
      'remarks': remarks.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (normalizedStatus == StudentProjectModel.statusEvaluated &&
        marksObtained != null) {
      payload['marksObtained'] = marksObtained.clamp(0.0, maxMarks);
      payload['evaluatedByUid'] = evaluatedByUid;
      payload['evaluatedByName'] = evaluatedByName;
      payload['evaluatedAt'] = FieldValue.serverTimestamp();
    } else {
      payload['marksObtained'] = null;
      payload['evaluatedByUid'] = '';
      payload['evaluatedByName'] = '';
      payload['evaluatedAt'] = null;
    }

    await _projectsCollection.doc(project.id).update(payload);
  }

  /// Deletes a single student project assignment record.
  Future<void> deleteProjectRecord(String projectDocId) async {
    final trimmed = projectDocId.trim();
    if (trimmed.isEmpty) return;
    await _projectsCollection.doc(trimmed).delete();
  }

  /// Deletes all records belonging to a batch project group (or selected IDs).
  Future<void> deleteProjectGroup(Iterable<String> projectDocIds) async {
    final ids =
        projectDocIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (ids.isEmpty) return;

    const chunkSize = 400;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final chunk = ids.sublist(
        i,
        (i + chunkSize) > ids.length ? ids.length : (i + chunkSize),
      );
      final batch = _db.batch();
      for (final id in chunk) {
        batch.delete(_projectsCollection.doc(id));
      }
      await batch.commit();
    }
  }
}
