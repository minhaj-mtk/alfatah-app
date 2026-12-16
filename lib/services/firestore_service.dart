import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants.dart';
import '../models/app_user.dart';
import '../models/teacher_model.dart';
import '../models/batch_model.dart';
import '../models/student_model.dart';
import '../models/class_model.dart';
import '../models/attendance_model.dart';
import '../models/faculty_model.dart';
import '../models/student_achievement_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static String? _syncedAdminUid;
  static Future<void>? _syncInFlight;
  static Future<void>? _studentSyncInFlight;

  static void resetUsernameLookupSyncCache() {
    _syncedAdminUid = null;
  }

  /// Normalizes a login username into a valid Firestore document ID for `username_lookup`.
  static String normalizeUsernameKey(String rawUsername) {
    final cleaned = rawUsername.trim().toLowerCase().replaceFirst(RegExp(r'^@+'), '');
    if (cleaned.isEmpty ||
        cleaned.contains('/') ||
        cleaned == '.' ||
        cleaned == '..') {
      return '';
    }
    return cleaned;
  }

  /// Minimal public lookup payload (no passwords or personal profile fields).
  static Map<String, dynamic> usernameLookupPayload({
    required String email,
    required String role,
    required bool active,
  }) {
    return {
      'email': email.trim().toLowerCase(),
      'role': role,
      'active': active,
    };
  }

  /// Minimal public student lookup payload (STRICTLY name, batchName, place, active).
  /// Never stores dob, rollNumber, registerNumber/admissionNo, phone, or email.
  static Map<String, dynamic> studentLookupPayload(StudentModel student) {
    return {
      'name': student.name.trim(),
      'batchName': student.batchName.trim(),
      'place': student.place.trim(),
      'active': student.status == AppConstants.statusActive,
    };
  }

  // ==================== USER SETUP & SEED ====================
  Future<void> createUserDocument(AppUser user) async {
    await _db.collection(AppConstants.usersCollection).doc(user.uid).set(user.toMap());
  }

  Future<bool> checkInitialAdminExists() async {
    try {
      // Check public metadata collections first so unauthenticated login checks
      // do not trigger a Firestore PERMISSION_DENIED warning on `users`.
      final configSnap = await _db.collection('app_config').limit(1).get();
      if (configSnap.docs.isNotEmpty) return true;

      final batchesSnap = await _db.collection(AppConstants.batchesCollection).limit(1).get();
      if (batchesSnap.docs.isNotEmpty) return true;

      final facultySnap = await _db.collection(AppConstants.facultyCollection).limit(1).get();
      if (facultySnap.docs.isNotEmpty) return true;

      final QuerySnapshot snapshot = await _db
          .collection(AppConstants.usersCollection)
          .where('role', isEqualTo: AppConstants.roleAdmin)
          .limit(1)
          .get();
      return snapshot.docs.isNotEmpty;
    } catch (_) {
      // Fail-closed: hide admin setup if read is restricted or fails
      return true;
    }
  }

  // ==================== TEACHER OPERATIONS ====================
  Stream<List<TeacherModel>> getTeachersStream() {
    return _db
        .collection(AppConstants.teachersCollection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => TeacherModel.fromMap(doc.data(), doc.id)).toList());
  }

  String newTeacherDocId() {
    return _db.collection(AppConstants.teachersCollection).doc().id;
  }

  Future<void> addTeacher(TeacherModel teacher) async {
    final docRef = teacher.teacherId.isNotEmpty
        ? _db.collection(AppConstants.teachersCollection).doc(teacher.teacherId)
        : _db.collection(AppConstants.teachersCollection).doc();
    final teacherData = teacher.toMap();
    teacherData['teacherId'] = docRef.id;

    // Batch write teacher doc + user doc
    final batch = _db.batch();
    batch.set(docRef, teacherData);

    final userDocRef = _db.collection(AppConstants.usersCollection).doc(teacher.authUid);
    final user = AppUser(
      uid: teacher.authUid,
      name: teacher.name,
      email: teacher.email,
      username: teacher.username.isNotEmpty ? teacher.username : teacher.displayUsername,
      phone: teacher.phone,
      role: AppConstants.roleTeacher,
      active: teacher.isActive,
      createdAt: DateTime.now(),
    );
    final userMap = user.toMap();
    userMap['photoUrl'] = teacher.photoUrl;
    batch.set(userDocRef, userMap);

    final usernameKey = normalizeUsernameKey(
      teacher.username.isNotEmpty ? teacher.username : teacher.displayUsername,
    );
    if (usernameKey.isNotEmpty && teacher.email.trim().isNotEmpty) {
      batch.set(
        _db.collection(AppConstants.usernameLookupCollection).doc(usernameKey),
        usernameLookupPayload(
          email: teacher.email,
          role: AppConstants.roleTeacher,
          active: teacher.isActive,
        ),
      );
    }

    await batch.commit();
  }

  Future<void> updateTeacher(TeacherModel teacher) async {
    String? previousUsername;
    try {
      final existing = await _db
          .collection(AppConstants.teachersCollection)
          .doc(teacher.teacherId)
          .get();
      if (existing.exists && existing.data() != null) {
        final data = existing.data()!;
        final rawUsername = (data['username'] ?? '').toString();
        final rawEmail = (data['email'] ?? '').toString();
        previousUsername = rawUsername.isNotEmpty
            ? rawUsername
            : (rawEmail.contains('@') ? rawEmail.split('@').first : rawEmail);
      }
    } catch (_) {}

    final normalizedUsername = normalizeUsernameKey(
      teacher.username.isNotEmpty ? teacher.username : teacher.displayUsername,
    );
    final storedUsername = normalizedUsername.isNotEmpty
        ? normalizedUsername
        : (teacher.username.isNotEmpty ? teacher.username : teacher.displayUsername);

    final updateData = <String, dynamic>{
      'name': teacher.name,
      'email': teacher.email,
      'phone': teacher.phone,
      'username': storedUsername,
      if (teacher.password.isNotEmpty) 'password': teacher.password,
      if (teacher.authUid.isNotEmpty) 'authUid': teacher.authUid,
      'status': teacher.status,
      'photoUrl': teacher.photoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final batch = _db.batch();
    batch.update(
      _db.collection(AppConstants.teachersCollection).doc(teacher.teacherId),
      updateData,
    );

    final oldKey = previousUsername != null ? normalizeUsernameKey(previousUsername) : '';
    if (oldKey.isNotEmpty && oldKey != normalizedUsername) {
      batch.delete(
        _db.collection(AppConstants.usernameLookupCollection).doc(oldKey),
      );
    }
    if (normalizedUsername.isNotEmpty && teacher.email.trim().isNotEmpty) {
      batch.set(
        _db.collection(AppConstants.usernameLookupCollection).doc(normalizedUsername),
        usernameLookupPayload(
          email: teacher.email,
          role: AppConstants.roleTeacher,
          active: teacher.isActive,
        ),
      );
    }
    await batch.commit();

    // Safely update corresponding user doc if authUid exists
    if (teacher.authUid.isNotEmpty) {
      try {
        await _db.collection(AppConstants.usersCollection).doc(teacher.authUid).set({
          'name': teacher.name,
          'email': teacher.email,
          'username': storedUsername,
          'phone': teacher.phone,
          'active': teacher.isActive,
          'photoUrl': teacher.photoUrl,
        }, SetOptions(merge: true));
      } catch (e) {
        if (kDebugMode) {
          debugPrint('FirestoreService.updateTeacher user doc merge notice: $e');
        }
      }
    }
  }

  Future<void> updateTeacherPhoto(String teacherId, String photoUrl, [String authUid = '']) async {
    await _db.collection(AppConstants.teachersCollection).doc(teacherId).update({
      'photoUrl': photoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (authUid.isNotEmpty) {
      try {
        await _db.collection(AppConstants.usersCollection).doc(authUid).set({
          'photoUrl': photoUrl,
        }, SetOptions(merge: true));
      } catch (e) {
        if (kDebugMode) {
          debugPrint('FirestoreService.updateTeacherPhoto user doc merge notice: $e');
        }
      }
    }
  }

  Future<void> deleteTeacher(
    String teacherId,
    String authUid, {
    String username = '',
  }) async {
    String lookupKey = normalizeUsernameKey(username);
    if (lookupKey.isEmpty && teacherId.isNotEmpty) {
      try {
        final existing = await _db
            .collection(AppConstants.teachersCollection)
            .doc(teacherId)
            .get();
        if (existing.exists && existing.data() != null) {
          final data = existing.data()!;
          final rawUser = (data['username'] ?? '').toString();
          final rawEmail = (data['email'] ?? '').toString();
          lookupKey = normalizeUsernameKey(
            rawUser.isNotEmpty ? rawUser : rawEmail.split('@').first,
          );
        }
      } catch (_) {}
    }

    final batch = _db.batch();
    batch.delete(_db.collection(AppConstants.teachersCollection).doc(teacherId));
    if (authUid.isNotEmpty) {
      batch.delete(_db.collection(AppConstants.usersCollection).doc(authUid));
    }
    if (lookupKey.isNotEmpty) {
      batch.delete(
        _db.collection(AppConstants.usernameLookupCollection).doc(lookupKey),
      );
    }
    await batch.commit();
  }

  /// Idempotent startup backfill for `username_lookup` when signed in as Admin.
  /// Uses single-doc `get()` checks rather than `list` queries so `allow list: if false`
  /// on `username_lookup` is strictly respected.
  Future<void> syncUsernameLookupIfAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;
    if (_syncedAdminUid == user.uid) return;
    if (_syncInFlight != null) {
      return _syncInFlight!;
    }

    final completer = _performAdminUsernameLookupSync(user);
    _syncInFlight = completer;
    try {
      await completer;
    } finally {
      _syncInFlight = null;
    }
  }

  Future<void> _performAdminUsernameLookupSync(User user) async {
    try {
      // Confirm caller is actually an Admin before querying protected collections
      bool isCallerAdmin =
          (user.email ?? '').trim().toLowerCase() == 'admin@alfatah.edu';
      if (!isCallerAdmin) {
        final userDoc =
            await _db.collection(AppConstants.usersCollection).doc(user.uid).get();
        final data = userDoc.data();
        if (userDoc.exists &&
            data != null &&
            data['role'] == AppConstants.roleAdmin &&
            data['active'] != false) {
          isCallerAdmin = true;
        }
      }
      if (!isCallerAdmin) return;

      // Sync username_lookup in its own guard so failures never block student_lookup backfill
      try {
        final desiredByKey = <String, Map<String, dynamic>>{};

        final usersSnap = await _db.collection(AppConstants.usersCollection).get();
        for (final doc in usersSnap.docs) {
          final data = doc.data();
          final role = (data['role'] ?? '').toString();
          if (role != AppConstants.roleAdmin && role != AppConstants.roleTeacher) {
            continue;
          }
          final email = (data['email'] ?? '').toString().trim().toLowerCase();
          if (email.isEmpty) continue;
          final rawUsername = (data['username'] ?? '').toString();
          final key = normalizeUsernameKey(
            rawUsername.isNotEmpty ? rawUsername : email.split('@').first,
          );
          if (key.isEmpty) continue;
          desiredByKey[key] = usernameLookupPayload(
            email: email,
            role: role,
            active: data['active'] != false,
          );
        }

        final teachersSnap =
            await _db.collection(AppConstants.teachersCollection).get();
        for (final doc in teachersSnap.docs) {
          final data = doc.data();
          final email = (data['email'] ?? '').toString().trim().toLowerCase();
          if (email.isEmpty) continue;
          final rawUsername = (data['username'] ?? '').toString();
          final key = normalizeUsernameKey(
            rawUsername.isNotEmpty ? rawUsername : email.split('@').first,
          );
          if (key.isEmpty) continue;
          desiredByKey[key] = usernameLookupPayload(
            email: email,
            role: AppConstants.roleTeacher,
            active: (data['status'] ?? AppConstants.statusActive) ==
                AppConstants.statusActive,
          );
        }

        final entriesToWrite = <MapEntry<String, Map<String, dynamic>>>[];
        for (final entry in desiredByKey.entries) {
          final docRef = _db
              .collection(AppConstants.usernameLookupCollection)
              .doc(entry.key);
          final snap = await docRef.get();
          final existing = snap.data();
          final desired = entry.value;
          final needsWrite = !snap.exists ||
              existing == null ||
              existing['email'] != desired['email'] ||
              existing['role'] != desired['role'] ||
              existing['active'] != desired['active'];
          if (needsWrite) {
            entriesToWrite.add(entry);
          }
        }

        const int chunkSize = 400;
        for (int i = 0; i < entriesToWrite.length; i += chunkSize) {
          final end = i + chunkSize > entriesToWrite.length
              ? entriesToWrite.length
              : i + chunkSize;
          final batch = _db.batch();
          for (final entry in entriesToWrite.sublist(i, end)) {
            batch.set(
              _db.collection(AppConstants.usernameLookupCollection).doc(entry.key),
              entry.value,
            );
          }
          await batch.commit();
        }
      } catch (e) {
        debugPrint('[UsernameLookup] Admin backfill notice: $e');
      }

      await _syncStudentLookupsOnStartup();

      _syncedAdminUid = user.uid;
    } catch (e) {
      debugPrint('syncUsernameLookupIfAdmin notice: $e');
    }
  }

  Future<void> syncStudentLookupsIfAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;
    bool isCallerAdmin =
        (user.email ?? '').trim().toLowerCase() == 'admin@alfatah.edu';
    if (!isCallerAdmin) {
      try {
        final userDoc =
            await _db.collection(AppConstants.usersCollection).doc(user.uid).get();
        final data = userDoc.data();
        if (userDoc.exists &&
            data != null &&
            data['role'] == AppConstants.roleAdmin &&
            data['active'] != false) {
          isCallerAdmin = true;
        }
      } catch (_) {}
    }
    if (isCallerAdmin) {
      await _syncStudentLookupsOnStartup();
    }
  }

  Future<void> _syncStudentLookupsOnStartup() async {
    if (_studentSyncInFlight != null) {
      return _studentSyncInFlight!;
    }
    final completer = _runStudentLookupsSync();
    _studentSyncInFlight = completer;
    try {
      await completer;
    } finally {
      _studentSyncInFlight = null;
    }
  }

  Future<void> _runStudentLookupsSync() async {
    try {
      final studentsSnap =
          await _db.collection(AppConstants.studentsCollection).get();
      final existingLookupsSnap =
          await _db.collection(AppConstants.studentLookupCollection).get();

      final existingById = <String, Map<String, dynamic>>{
        for (final doc in existingLookupsSnap.docs) doc.id: doc.data(),
      };
      final activeIds = <String>{};
      final ops = <void Function(WriteBatch)>[];

      for (final doc in studentsSnap.docs) {
        activeIds.add(doc.id);
        final student = StudentModel.fromMap(doc.data(), doc.id);
        final desired = studentLookupPayload(student);
        final cur = existingById[doc.id];

        final needsWrite = cur == null ||
            cur['name'] != desired['name'] ||
            cur['batchName'] != desired['batchName'] ||
            cur['place'] != desired['place'] ||
            cur['active'] != desired['active'] ||
            cur.length != desired.length;
        if (needsWrite) {
          final ref =
              _db.collection(AppConstants.studentLookupCollection).doc(doc.id);
          ops.add((b) => b.set(ref, desired));
        }
      }

      for (final lookupDoc in existingLookupsSnap.docs) {
        if (!activeIds.contains(lookupDoc.id)) {
          ops.add((b) => b.delete(lookupDoc.reference));
        }
      }

      const int chunkSize = 400;
      for (int i = 0; i < ops.length; i += chunkSize) {
        final end = i + chunkSize > ops.length ? ops.length : i + chunkSize;
        final batch = _db.batch();
        for (final applyOp in ops.sublist(i, end)) {
          applyOp(batch);
        }
        await batch.commit();
      }
      debugPrint('[StudentLookup] Synced student_lookup for ${activeIds.length} student(s) (${ops.length} write/delete op(s)).');
    } catch (e) {
      debugPrint('[StudentLookup] _syncStudentLookupsOnStartup error: $e');
    }
  }

  // ==================== BATCH OPERATIONS ====================
  Stream<List<BatchModel>> getBatchesStream() {
    return _db
        .collection(AppConstants.batchesCollection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => BatchModel.fromMap(doc.data(), doc.id)).toList());
  }

  Future<void> addBatch(BatchModel batch) async {
    final docRef = _db.collection(AppConstants.batchesCollection).doc();
    final map = batch.toMap();
    map['batchId'] = docRef.id;
    await docRef.set(map);
  }

  Future<void> updateBatch(BatchModel batch) async {
    await _db.collection(AppConstants.batchesCollection).doc(batch.batchId).update(batch.toMap());
  }

  Future<void> deleteBatch(String batchId) async {
    await _db.collection(AppConstants.batchesCollection).doc(batchId).delete();
  }

  // ==================== STUDENT OPERATIONS ====================
  Stream<List<StudentModel>> getStudentsStream() {
    return _db
        .collection(AppConstants.studentsCollection)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => StudentModel.fromMap(doc.data(), doc.id))
            .toList()
          ..sort(StudentModel.compareByRollNumber));
  }

  Stream<List<StudentModel>> getStudentsByBatchStream(String batchId) {
    return _db
        .collection(AppConstants.studentsCollection)
        .where('batchId', isEqualTo: batchId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => StudentModel.fromMap(doc.data(), doc.id))
            .toList()
          ..sort(StudentModel.compareByRollNumber));
  }

  int _extractMaxRegisterSeq(Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs, int year) {
    int maxSeq = 0;
    final prefix = 'REG-$year-';
    for (final doc in docs) {
      final reg = doc.data()['registerNumber']?.toString() ?? '';
      if (reg.startsWith(prefix)) {
        final tail = int.tryParse(reg.substring(prefix.length)) ?? 0;
        if (tail > maxSeq) maxSeq = tail;
      }
    }
    return maxSeq;
  }

  Future<String> getNextRegisterNumberPreview() async {
    try {
      final year = DateTime.now().year;
      final counterDoc = await _db.collection('counters').doc('studentCounter').get();
      int counterVal = 0;
      if (counterDoc.exists && counterDoc.data() != null) {
        counterVal = (counterDoc.data()!['lastNumber'] as num?)?.toInt() ?? 0;
      }
      final existing = await _db.collection(AppConstants.studentsCollection).get();
      final maxExisting = _extractMaxRegisterSeq(existing.docs, year);
      final base = counterVal > maxExisting ? counterVal : maxExisting;
      final nextCount = base + 1;
      return 'REG-$year-${nextCount.toString().padLeft(3, '0')}';
    } catch (_) {
      final year = DateTime.now().year;
      return 'REG-$year-001';
    }
  }

  Future<StudentModel> addStudent(StudentModel student) async {
    // 1. Prevent duplicate roll number in same batch
    final duplicateQuery = await _db
        .collection(AppConstants.studentsCollection)
        .where('batchId', isEqualTo: student.batchId)
        .where('rollNumber', isEqualTo: student.rollNumber.trim())
        .get();

    if (duplicateQuery.docs.isNotEmpty) {
      throw Exception('Roll number already assigned in this batch');
    }

    // 2. Check existing max register sequence so counter never collides with existing students
    final year = DateTime.now().year;
    final counterRef = _db.collection('counters').doc('studentCounter');
    final existingDocs = await _db.collection(AppConstants.studentsCollection).get();
    final maxExistingSeq = _extractMaxRegisterSeq(existingDocs.docs, year);

    final docRef = _db.collection(AppConstants.studentsCollection).doc();

    return await _db.runTransaction<StudentModel>((transaction) async {
      final counterSnapshot = await transaction.get(counterRef);
      int counterVal = 0;
      if (counterSnapshot.exists && counterSnapshot.data() != null) {
        counterVal = (counterSnapshot.data()!['lastNumber'] as num?)?.toInt() ?? 0;
      }
      final base = counterVal > maxExistingSeq ? counterVal : maxExistingSeq;
      final nextCount = base + 1;

      final regNumber = 'REG-$year-${nextCount.toString().padLeft(3, '0')}';

      final map = student.toMap();
      map['studentId'] = docRef.id;
      map['registerNumber'] = regNumber;

      transaction.set(counterRef, {
        'lastNumber': nextCount,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      transaction.set(docRef, map);
      transaction.set(
        _db.collection(AppConstants.studentLookupCollection).doc(docRef.id),
        studentLookupPayload(student),
      );

      return student.copyWith(
        registerNumber: regNumber,
      );
    });
  }

  Future<void> updateStudent(StudentModel student) async {
    // Check roll number uniqueness within this batch
    final duplicateQuery = await _db
        .collection(AppConstants.studentsCollection)
        .where('batchId', isEqualTo: student.batchId)
        .where('rollNumber', isEqualTo: student.rollNumber.trim())
        .get();

    for (var doc in duplicateQuery.docs) {
      if (doc.id != student.studentId) {
        throw Exception('Roll number already assigned in this batch');
      }
    }

    final docRef = _db.collection(AppConstants.studentsCollection).doc(student.studentId);
    final existingDoc = await docRef.get();
    String finalRegNumber = student.registerNumber;
    if (existingDoc.exists && finalRegNumber.isEmpty) {
      finalRegNumber = existingDoc.data()?['registerNumber']?.toString() ?? '';
    }

    final map = student.toMap();
    if (finalRegNumber.isNotEmpty) {
      map['registerNumber'] = finalRegNumber;
    }

    final batch = _db.batch();
    batch.update(docRef, map);
    batch.set(
      _db.collection(AppConstants.studentLookupCollection).doc(student.studentId),
      studentLookupPayload(student),
    );
    await batch.commit();
  }

  Future<void> deleteStudent(String studentId) async {
    final batch = _db.batch();
    batch.delete(_db.collection(AppConstants.studentsCollection).doc(studentId));
    batch.delete(_db.collection(AppConstants.studentLookupCollection).doc(studentId));
    await batch.commit();
  }

  Future<List<StudentLookupEntry>> fetchActiveStudentLookups() async {
    try {
      QuerySnapshot<Map<String, dynamic>> snap;
      try {
        snap = await _db
            .collection(AppConstants.studentLookupCollection)
            .where('active', isEqualTo: true)
            .get();
      } on FirebaseException catch (e) {
        debugPrint('[StudentLookup] Active query error (${e.code}): ${e.message}');
        snap = await _db.collection(AppConstants.studentLookupCollection).get();
      }

      if (snap.docs.isEmpty) {
        try {
          final fallbackSnap =
              await _db.collection(AppConstants.studentLookupCollection).get();
          if (fallbackSnap.docs.isNotEmpty) {
            snap = fallbackSnap;
          }
        } catch (_) {}
      }

      final entries = snap.docs
          .where((doc) => doc.data()['active'] != false)
          .map((doc) => StudentLookupEntry.fromMap(doc.data(), doc.id))
          .where((e) => e.name.isNotEmpty)
          .toList();

      if (entries.isEmpty) {
        debugPrint('[StudentLookup] student_lookup returned 0 active docs.');
      } else {
        debugPrint('[StudentLookup] Loaded ${entries.length} student_lookup profile(s).');
      }

      entries.sort((a, b) {
        final cmpName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        if (cmpName != 0) return cmpName;
        final cmpBatch = a.batchName.toLowerCase().compareTo(b.batchName.toLowerCase());
        if (cmpBatch != 0) return cmpBatch;
        return a.place.toLowerCase().compareTo(b.place.toLowerCase());
      });
      return entries;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        debugPrint('[StudentLookup] PERMISSION_DENIED reading student_lookup: ${e.message}');
      } else {
        debugPrint('[StudentLookup] FirebaseException (${e.code}): ${e.message}');
      }
      return [];
    } catch (e) {
      debugPrint('[StudentLookup] Unexpected fetch error: $e');
      return [];
    }
  }

  Future<StudentModel?> getStudentById(String studentId) async {
    try {
      final doc = await _db.collection(AppConstants.studentsCollection).doc(studentId).get();
      if (doc.exists && doc.data() != null) {
        return StudentModel.fromMap(doc.data()!, doc.id);
      }
    } catch (_) {}
    return null;
  }

  Future<StudentModel?> findStudentByAuthUid(String authUid) async {
    try {
      final snap = await _db
          .collection(AppConstants.studentsCollection)
          .where('authUid', isEqualTo: authUid)
          .limit(1)
          .get();
      if (snap.docs.isNotEmpty) {
        return StudentModel.fromMap(snap.docs.first.data(), snap.docs.first.id);
      }
    } catch (_) {}
    return null;
  }

  Future<int> deleteDemoStudents() async {
    final snapshot = await _db.collection(AppConstants.studentsCollection).get();
    final List<DocumentReference> refsToDelete = [];
    int count = 0;
    for (var doc in snapshot.docs) {
      final data = doc.data();
      final id = doc.id;
      final email = data['email']?.toString() ?? '';
      final roll = data['rollNumber']?.toString() ?? '';
      if (id.startsWith('std_') || email.endsWith('@student.al-fatah.edu') || roll.startsWith('CS24-') || roll.startsWith('SE24-') || roll.startsWith('AI24-') || roll.startsWith('IT24-')) {
        refsToDelete.add(doc.reference);
        refsToDelete.add(_db.collection(AppConstants.studentLookupCollection).doc(doc.id));
        count++;
      }
    }
    await _commitDeletesInBatches(refsToDelete);
    return count;
  }

  Future<int> deleteAllStudents() async {
    final snapshot = await _db.collection(AppConstants.studentsCollection).get();
    final lookupSnap = await _db.collection(AppConstants.studentLookupCollection).get();
    final refs = <DocumentReference>[
      ...snapshot.docs.map((d) => d.reference),
      ...lookupSnap.docs.map((d) => d.reference),
    ];
    await _commitDeletesInBatches(refs);
    return snapshot.docs.length;
  }

  Future<void> _commitDeletesInBatches(List<DocumentReference> refs) async {
    if (refs.isEmpty) return;
    const int chunkSize = 400;
    for (int i = 0; i < refs.length; i += chunkSize) {
      final end = i + chunkSize > refs.length ? refs.length : i + chunkSize;
      final batch = _db.batch();
      for (final ref in refs.sublist(i, end)) {
        batch.delete(ref);
      }
      await batch.commit();
    }
  }

  // ==================== CLASS OPERATIONS ====================
  Stream<List<ClassModel>> getClassesStream() {
    return _db
        .collection(AppConstants.classesCollection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => ClassModel.fromMap(doc.data(), doc.id)).toList());
  }

  Stream<List<ClassModel>> getTeacherClassesStream(String teacherId) {
    return _db
        .collection(AppConstants.classesCollection)
        .where('teacherId', isEqualTo: teacherId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => ClassModel.fromMap(doc.data(), doc.id)).toList());
  }

  Future<void> addClass(ClassModel classModel) async {
    final docRef = _db.collection(AppConstants.classesCollection).doc();
    final map = classModel.toMap(forCreation: true);
    map['classId'] = docRef.id;
    await docRef.set(map);
  }

  Future<void> updateClass(ClassModel classModel) async {
    await _db.collection(AppConstants.classesCollection).doc(classModel.classId).update(classModel.toMap());
  }

  Future<void> deleteClass(String classId) async {
    await _db.collection(AppConstants.classesCollection).doc(classId).delete();
  }

  // ==================== ATTENDANCE OPERATIONS ====================
  // Fetch attendance records for a specific class
  Stream<List<AttendanceModel>> getClassAttendanceStream(String classId) {
    return _db
        .collection(AppConstants.attendanceCollection)
        .where('classId', isEqualTo: classId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => AttendanceModel.fromMap(doc.data(), doc.id)).toList());
  }

  // Fetch attendance records for a specific class on a specific date (YYYY-MM-DD)
  Future<List<AttendanceModel>> getClassAttendanceForDate(String classId, String date) async {
    try {
      final snap = await _db
          .collection(AppConstants.attendanceCollection)
          .where('classId', isEqualTo: classId)
          .where('date', isEqualTo: date)
          .get();
      return snap.docs.map((doc) => AttendanceModel.fromMap(doc.data(), doc.id)).toList();
    } catch (_) {
      return [];
    }
  }

  // Save attendance batch write with deterministic ID: classId_studentId_date
  Future<void> saveBatchAttendance(List<AttendanceModel> records) async {
    final WriteBatch batch = _db.batch();

    for (var record in records) {
      // Deterministic document ID prevents duplicate attendance records for same student, class & date
      final String docId = record.attendanceId.isNotEmpty
          ? record.attendanceId
          : (record.date.isNotEmpty
              ? '${record.classId}_${record.studentId}_${record.date}'
              : '${record.classId}_${record.studentId}');
      final DocumentReference ref = _db.collection(AppConstants.attendanceCollection).doc(docId);
      final map = record.toMap();
      batch.set(ref, map, SetOptions(merge: true));

      // Also save into student's attendanceLogs sub-collection
      if (record.studentId.isNotEmpty) {
        final String logDocId = record.date.isNotEmpty
            ? '${record.classId}_${record.date}'
            : record.classId;
        final DocumentReference logRef = _db
            .collection(AppConstants.studentsCollection)
            .doc(record.studentId)
            .collection('attendanceLogs')
            .doc(logDocId);
        batch.set(logRef, map, SetOptions(merge: true));
      }
    }

    await batch.commit();
  }

  // Fetch all attendance for Admin inspection
  Stream<List<AttendanceModel>> getAllAttendanceStream() {
    return _db
        .collection(AppConstants.attendanceCollection)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => AttendanceModel.fromMap(doc.data(), doc.id)).toList());
  }

  // Fetch attendance records for a specific student
  Stream<List<AttendanceModel>> getStudentAttendanceStream(String studentId) {
    return _db
        .collection(AppConstants.attendanceCollection)
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => AttendanceModel.fromMap(doc.data(), doc.id)).toList());
  }

  /// Updates an existing attendance record (status, date, remarks) across both
  /// `attendance` and `students/{studentId}/attendanceLogs`, migrating doc IDs
  /// atomically if the date changed.
  Future<void> updateAttendanceRecord(
    AttendanceModel oldRecord,
    AttendanceModel updatedRecord,
  ) async {
    final batch = _db.batch();
    final targetDocId = (oldRecord.date == updatedRecord.date &&
            oldRecord.attendanceId.isNotEmpty)
        ? oldRecord.attendanceId
        : (updatedRecord.date.isNotEmpty
            ? '${updatedRecord.classId}_${updatedRecord.studentId}_${updatedRecord.date}'
            : '${updatedRecord.classId}_${updatedRecord.studentId}');

    final payload =
        updatedRecord.copyWith(attendanceId: targetDocId).toMap();
    final newRef =
        _db.collection(AppConstants.attendanceCollection).doc(targetDocId);
    batch.set(newRef, payload, SetOptions(merge: true));

    if (oldRecord.attendanceId.isNotEmpty &&
        oldRecord.attendanceId != targetDocId) {
      batch.delete(
        _db
            .collection(AppConstants.attendanceCollection)
            .doc(oldRecord.attendanceId),
      );
    }

    if (updatedRecord.studentId.isNotEmpty) {
      final newLogId = updatedRecord.date.isNotEmpty
          ? '${updatedRecord.classId}_${updatedRecord.date}'
          : updatedRecord.classId;
      final newLogRef = _db
          .collection(AppConstants.studentsCollection)
          .doc(updatedRecord.studentId)
          .collection('attendanceLogs')
          .doc(newLogId);
      batch.set(newLogRef, payload, SetOptions(merge: true));

      final oldLogId = oldRecord.date.isNotEmpty
          ? '${oldRecord.classId}_${oldRecord.date}'
          : oldRecord.classId;
      if (oldLogId.isNotEmpty && oldLogId != newLogId) {
        batch.delete(
          _db
              .collection(AppConstants.studentsCollection)
              .doc(oldRecord.studentId)
              .collection('attendanceLogs')
              .doc(oldLogId),
        );
      }
    }

    await batch.commit();
  }

  int _queueAttendanceDeletes(WriteBatch batch, AttendanceModel record) {
    int ops = 0;
    if (record.attendanceId.isNotEmpty) {
      batch.delete(
        _db
            .collection(AppConstants.attendanceCollection)
            .doc(record.attendanceId),
      );
      ops++;
    }
    if (record.studentId.isNotEmpty && record.classId.isNotEmpty) {
      final logId = record.date.isNotEmpty
          ? '${record.classId}_${record.date}'
          : record.classId;
      batch.delete(
        _db
            .collection(AppConstants.studentsCollection)
            .doc(record.studentId)
            .collection('attendanceLogs')
            .doc(logId),
      );
      ops++;
    }
    return ops;
  }

  /// Permanently removes an attendance record from both `attendance` and the
  /// student's `attendanceLogs` subcollection.
  Future<void> deleteAttendanceRecord(AttendanceModel record) async {
    final batch = _db.batch();
    final ops = _queueAttendanceDeletes(batch, record);
    if (ops > 0) {
      await batch.commit();
    }
  }

  /// Permanently deletes all [records] across `attendance` and each student's
  /// `attendanceLogs` subcollection in `WriteBatch` chunks (up to 450
  /// operations per batch so large bulk deletes never exceed Firestore's limit).
  Future<int> deleteAttendanceRecordsBulk(List<AttendanceModel> records) async {
    if (records.isEmpty) return 0;
    const int maxOpsPerBatch = 450;
    WriteBatch batch = _db.batch();
    int opsInBatch = 0;
    int deletedRecords = 0;

    for (final record in records) {
      final neededOps = (record.attendanceId.isNotEmpty ? 1 : 0) +
          ((record.studentId.isNotEmpty && record.classId.isNotEmpty) ? 1 : 0);
      if (neededOps == 0) continue;

      if (opsInBatch > 0 && opsInBatch + neededOps > maxOpsPerBatch) {
        await batch.commit();
        batch = _db.batch();
        opsInBatch = 0;
      }

      opsInBatch += _queueAttendanceDeletes(batch, record);
      deletedRecords++;
    }

    if (opsInBatch > 0) {
      await batch.commit();
    }
    return deletedRecords;
  }

  // ==================== SETTINGS OPERATIONS ====================
  Future<Map<String, dynamic>?> getSettings() async {
    final doc = await _db.collection(AppConstants.settingsCollection).doc('institution_info').get();
    return doc.data();
  }

  Future<void> updateSettings(Map<String, dynamic> data) async {
    await _db.collection(AppConstants.settingsCollection).doc('institution_info').set(data, SetOptions(merge: true));
  }

  // ==================== FACULTY / MUDARRIS OPERATIONS ====================
  Stream<List<FacultyModel>> getFacultyStream() {
    return _db
        .collection(AppConstants.facultyCollection)
        .orderBy('order', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => FacultyModel.fromMap(doc.data(), doc.id)).toList());
  }

  Future<void> addFaculty(FacultyModel faculty) async {
    final docRef = faculty.facultyId.isNotEmpty
        ? _db.collection(AppConstants.facultyCollection).doc(faculty.facultyId)
        : _db.collection(AppConstants.facultyCollection).doc();
    final data = faculty.toMap(forCreation: true);
    data['facultyId'] = docRef.id;
    await docRef.set(data);
  }

  Future<void> updateFaculty(FacultyModel faculty) async {
    final docRef = _db.collection(AppConstants.facultyCollection).doc(faculty.facultyId);
    final data = faculty.toMap();
    data['updatedAt'] = FieldValue.serverTimestamp();
    await docRef.set(data, SetOptions(merge: true));
  }

  Future<void> deleteFaculty(String facultyId) async {
    await _db.collection(AppConstants.facultyCollection).doc(facultyId).delete();
  }

  // ==================== STUDENT ACHIEVEMENTS OPERATIONS ====================
  /// Real-time stream of student achievements ordered by `sortOrder` asc, then `createdAt` desc.
  Stream<List<StudentAchievement>> streamAchievements() {
    return _db
        .collection(AppConstants.studentAchievementsCollection)
        .snapshots()
        .map((snapshot) {
      final achievements = snapshot.docs
          .map((doc) => StudentAchievement.fromFirestore(doc))
          .toList();
      achievements.sort((a, b) {
        final orderCmp = a.sortOrder.compareTo(b.sortOrder);
        if (orderCmp != 0) return orderCmp;
        return b.createdAt.compareTo(a.createdAt);
      });
      return achievements;
    });
  }

  /// Creates a new student achievement document and returns its Firestore ID.
  Future<String> addAchievement(StudentAchievement achievement) async {
    final col = _db.collection(AppConstants.studentAchievementsCollection);
    final docRef = achievement.id.isNotEmpty ? col.doc(achievement.id) : col.doc();
    final toSave = achievement.copyWith(id: docRef.id);
    await docRef.set(toSave.toMap(forCreation: true));
    return docRef.id;
  }

  /// Updates an existing student achievement document.
  Future<void> updateAchievement(StudentAchievement achievement) async {
    final docRef = _db
        .collection(AppConstants.studentAchievementsCollection)
        .doc(achievement.id);
    await docRef.set(achievement.toMap(), SetOptions(merge: true));
  }

  /// Deletes a student achievement document by ID.
  Future<void> deleteAchievement(String id) async {
    await _db
        .collection(AppConstants.studentAchievementsCollection)
        .doc(id)
        .delete();
  }
}
