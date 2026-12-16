import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/app_user.dart';
import '../models/student_model.dart';
import '../core/constants.dart';
import '../firebase_options.dart';
import 'firestore_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static final List<VoidCallback> _beforeSignOutListeners = [];

  static VoidCallback registerBeforeSignOut(VoidCallback listener) {
    _beforeSignOutListeners.add(listener);
    return () => _beforeSignOutListeners.remove(listener);
  }

  static void notifyBeforeSignOut() {
    for (final listener in List<VoidCallback>.from(_beforeSignOutListeners)) {
      try {
        listener();
      } catch (_) {}
    }
  }

  // Stream of currentUser
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  // Sign in with email or username and password (Teacher / Admin)
  Future<AppUser> signIn(String emailOrUsername, String password) async {
    bool isEmailInput = false;
    bool resolvedViaLookup = false;
    try {
      final rawTrimmed = emailOrUsername.trim().toLowerCase();
      final withoutLeadingAt = rawTrimmed.replaceFirst(RegExp(r'^@+'), '');
      if (withoutLeadingAt.isEmpty || password.isEmpty) {
        throw Exception('Please enter your email/username and password.');
      }

      // Clear any previous anonymous or stale session before authenticating
      if (_auth.currentUser != null) {
        notifyBeforeSignOut();
        FirestoreService.resetUsernameLookupSyncCache();
        await _auth.signOut();
      }

      isEmailInput = withoutLeadingAt.contains('@');
      late String resolvedEmail;

      if (isEmailInput) {
        resolvedEmail = withoutLeadingAt;
      } else {
        final normalizedUsername =
            FirestoreService.normalizeUsernameKey(withoutLeadingAt);
        if (normalizedUsername.isEmpty) {
          throw Exception('Please enter a valid email address or username.');
        }

        String? lookupEmail;
        try {
          final lookupDoc = await _firestore
              .collection(AppConstants.usernameLookupCollection)
              .doc(normalizedUsername)
              .get();
          if (lookupDoc.exists && lookupDoc.data() != null) {
            final data = lookupDoc.data()!;
            if (data['active'] == false) {
              throw Exception(
                'This account has been deactivated. Please contact the Administrator.',
              );
            }
            final candidate = (data['email'] ?? '').toString().trim().toLowerCase();
            if (candidate.isNotEmpty) {
              lookupEmail = candidate;
            }
          }
        } catch (e) {
          if (e.toString().contains('deactivated')) rethrow;
        }

        if (lookupEmail != null) {
          resolvedEmail = lookupEmail;
          resolvedViaLookup = true;
        } else {
          resolvedEmail = normalizedUsername == 'admin'
              ? 'admin@alfatah.edu'
              : '$normalizedUsername@alfatah.edu';
        }
      }

      final UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: resolvedEmail,
        password: password,
      );

      final User? firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw Exception('Authentication failed. Please try again.');
      }

      final AppUser? profile = await getUserProfile(
        firebaseUser.uid,
        email: firebaseUser.email,
        displayName: firebaseUser.displayName,
        isAnonymous: firebaseUser.isAnonymous,
      );

      if (profile == null) {
        await _auth.signOut();
        throw Exception('No authorized profile found for this account.');
      }

      if (!profile.active) {
        await _auth.signOut();
        throw Exception('This account has been deactivated. Please contact the Administrator.');
      }

      return profile;
    } on FirebaseAuthException catch (e) {
      if (!isEmailInput && !resolvedViaLookup &&
          (e.code == 'user-not-found' || e.code == 'invalid-credential')) {
        throw Exception(
          'Username not found or invalid credentials. Please check your username or sign in with your registered email address.',
        );
      }
      if (resolvedViaLookup &&
          (e.code == 'wrong-password' || e.code == 'invalid-credential')) {
        throw Exception('Incorrect password. Please try again.');
      }
      throw Exception(_handleAuthException(e));
    } catch (e) {
      rethrow;
    }
  }

  bool _matchesStudentDob(
    StudentModel s,
    Map<String, dynamic> data,
    DateTime dob,
  ) {
    if (s.dob != null) {
      return s.dob!.year == dob.year &&
          s.dob!.month == dob.month &&
          s.dob!.day == dob.day;
    }
    final raw = data['dob'];
    if (raw is Timestamp) {
      final dt = raw.toDate();
      return dt.year == dob.year && dt.month == dob.month && dt.day == dob.day;
    }
    return false;
  }

  // Sign in as Student using Name / Admission Number / Roll Number (or selected studentId) and Date of Birth
  Future<AppUser> signInStudent(
    String identifier,
    DateTime dob, {
    String? studentId,
  }) async {
    bool signedInForLookup = false;
    try {
      final cleanId = identifier.trim().toLowerCase();
      final selectedStudentId = (studentId ?? '').trim();
      if (cleanId.isEmpty && selectedStudentId.isEmpty) {
        throw Exception('Please enter your Admission Number, Roll Number, or Name.');
      }

      // Ensure an authenticated Firebase session exists before reading protected student records
      if (_auth.currentUser != null && !_auth.currentUser!.isAnonymous) {
        notifyBeforeSignOut();
        await _auth.signOut();
      }
      if (_auth.currentUser == null) {
        try {
          await _auth.signInAnonymously();
          signedInForLookup = true;
        } on FirebaseAuthException {
          throw Exception('Student login service is currently unavailable. Please contact the Administrator.');
        }
      }

      StudentModel? matchedStudent;

      if (selectedStudentId.isNotEmpty) {
        final doc = await _firestore
            .collection(AppConstants.studentsCollection)
            .doc(selectedStudentId)
            .get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          final candidate = StudentModel.fromMap(data, doc.id);
          if (_matchesStudentDob(candidate, data, dob)) {
            matchedStudent = candidate;
          }
        }
      } else {
        final studentsSnap =
            await _firestore.collection(AppConstants.studentsCollection).get();

        for (var doc in studentsSnap.docs) {
          final data = doc.data();
          final s = StudentModel.fromMap(data, doc.id);

          final reg = s.registerNumber.trim().toLowerCase();
          final roll = s.rollNumber.trim().toLowerCase();
          final name = s.name.trim().toLowerCase();
          final email = s.email.trim().toLowerCase();
          final docId = s.studentId.trim().toLowerCase();

          final matchesIdentifier = (reg.isNotEmpty && reg == cleanId) ||
              (roll.isNotEmpty && roll == cleanId) ||
              (name.isNotEmpty &&
                  (name == cleanId ||
                      cleanId.contains(name) ||
                      name.contains(cleanId))) ||
              (email.isNotEmpty && email == cleanId) ||
              (docId.isNotEmpty && docId == cleanId);

          if (matchesIdentifier && _matchesStudentDob(s, data, dob)) {
            matchedStudent = s;
            break;
          }
        }
      }

      if (matchedStudent == null) {
        if (signedInForLookup) {
          notifyBeforeSignOut();
          await _auth.signOut();
        }
        throw Exception('Invalid student details or date of birth');
      }

      if (matchedStudent.status != AppConstants.statusActive) {
        if (signedInForLookup) {
          notifyBeforeSignOut();
          await _auth.signOut();
        }
        throw Exception('Your student account is inactive. Please contact the Administrator.');
      }

      // Establish Firebase Auth session
      final firebaseUser = await _establishStudentAuthSession(matchedStudent, dob);

      // Persist student profile in users collection so session can be restored on app restart
      await _firestore.collection(AppConstants.usersCollection).doc(firebaseUser.uid).set({
        'uid': firebaseUser.uid,
        'studentId': matchedStudent.studentId,
        'name': matchedStudent.name,
        'email': matchedStudent.email.isNotEmpty
            ? matchedStudent.email
            : '${matchedStudent.rollNumber.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}@student.alfatah.edu',
        'username': matchedStudent.rollNumber.isNotEmpty ? matchedStudent.rollNumber : matchedStudent.registerNumber,
        'role': AppConstants.roleStudent,
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return AppUser(
        uid: firebaseUser.uid,
        name: matchedStudent.name,
        email: matchedStudent.email,
        username: matchedStudent.rollNumber,
        role: AppConstants.roleStudent,
        active: true,
        createdAt: DateTime.now(),
        studentId: matchedStudent.studentId,
        studentProfile: matchedStudent,
      );
    } catch (e) {
      if (signedInForLookup && _auth.currentUser?.isAnonymous == true) {
        try {
          // Only sign out on failure if users doc wasn't linked
          final uid = _auth.currentUser!.uid;
          final uDoc = await _firestore.collection(AppConstants.usersCollection).doc(uid).get();
          if (!uDoc.exists) {
            notifyBeforeSignOut();
            await _auth.signOut();
          }
        } catch (_) {
          notifyBeforeSignOut();
          await _auth.signOut();
        }
      }
      rethrow;
    }
  }

  Future<User> _establishStudentAuthSession(StudentModel student, DateTime dob) async {
    final current = _auth.currentUser;
    if (current != null) {
      try {
        await current.updateDisplayName(student.name);
      } catch (_) {}
      return current;
    }

    // Fallback: Anonymous Authentication
    try {
      final cred = await _auth.signInAnonymously();
      if (cred.user != null) {
        try {
          await cred.user!.updateDisplayName(student.name);
        } catch (_) {}
        return cred.user!;
      }
    } catch (_) {}

    throw Exception('Unable to establish student authentication session.');
  }

  // Fetch AppUser profile from Firestore across users, teachers, and students collections
  Future<AppUser?> getUserProfile(
    String uid, {
    String? email,
    String? displayName,
    bool? isAnonymous,
  }) async {
    try {
      final rawEmail = email?.trim() ?? '';
      final inputEmail = rawEmail.toLowerCase();
      final bool isAnonSession = isAnonymous ?? (_auth.currentUser?.isAnonymous ?? false);

      // 1. Check users collection by doc id (handles Student, Admin, or Teacher users)
      try {
        final DocumentSnapshot doc = await _firestore.collection(AppConstants.usersCollection).doc(uid).get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data() as Map<String, dynamic>;
          StudentModel? studentProfile;
          if (data['role'] == AppConstants.roleStudent) {
            final sId = data['studentId']?.toString();
            if (sId != null && sId.isNotEmpty) {
              final sDoc = await _firestore.collection(AppConstants.studentsCollection).doc(sId).get();
              if (sDoc.exists && sDoc.data() != null) {
                studentProfile = StudentModel.fromMap(sDoc.data() as Map<String, dynamic>, sDoc.id);
              }
            }
          }
          return AppUser.fromMap(data, doc.id, studentProfile: studentProfile);
        }
      } catch (_) {}

      // 2. If currently logged in anonymously and not linked to any student or user, return null
      if (isAnonSession) {
        return null;
      }

      // 3. Check teachers collection by doc id or authUid
      try {
        final DocumentSnapshot tDoc = await _firestore.collection(AppConstants.teachersCollection).doc(uid).get();
        if (tDoc.exists && tDoc.data() != null) {
          final data = tDoc.data() as Map<String, dynamic>;
          return AppUser(
            uid: tDoc.id,
            name: data['name'] ?? 'Teacher',
            email: data['email'] ?? '',
            username: (data['username'] ?? '').toString().isNotEmpty ? data['username'] : 'teacher',
            role: AppConstants.roleTeacher,
            active: (data['status'] ?? 'active') == 'active',
            createdAt: DateTime.now(),
            photoUrl: (data['photoUrl'] ?? data['photoURL'] ?? data['avatarUrl'] ?? data['avatarURL'])?.toString(),
          );
        }
      } catch (_) {}

      try {
        final tQuery = await _firestore
            .collection(AppConstants.teachersCollection)
            .where('authUid', isEqualTo: uid)
            .limit(1)
            .get();
        if (tQuery.docs.isNotEmpty) {
          final data = tQuery.docs.first.data();
          return AppUser(
            uid: tQuery.docs.first.id,
            name: data['name'] ?? 'Teacher',
            email: data['email'] ?? '',
            username: (data['username'] ?? '').toString().isNotEmpty ? data['username'] : 'teacher',
            role: AppConstants.roleTeacher,
            active: (data['status'] ?? 'active') == 'active',
            createdAt: DateTime.now(),
            photoUrl: (data['photoUrl'] ?? data['photoURL'] ?? data['avatarUrl'] ?? data['avatarURL'])?.toString(),
          );
        }
      } catch (_) {}

      // 4. Check teachers / users by verified Firebase Auth email
      if (inputEmail.isNotEmpty) {
        final emailCandidates = <String>{inputEmail, if (rawEmail.isNotEmpty) rawEmail};

        for (final candidate in emailCandidates) {
          try {
            final emailQuery = await _firestore
                .collection(AppConstants.teachersCollection)
                .where('email', isEqualTo: candidate)
                .limit(1)
                .get();
            if (emailQuery.docs.isNotEmpty) {
              final data = emailQuery.docs.first.data();
              return AppUser(
                uid: emailQuery.docs.first.id,
                name: data['name'] ?? 'Teacher',
                email: data['email'] ?? candidate,
                username: (data['username'] ?? '').toString().isNotEmpty ? data['username'] : 'teacher',
                role: AppConstants.roleTeacher,
                active: (data['status'] ?? 'active') == 'active',
                createdAt: DateTime.now(),
                photoUrl: (data['photoUrl'] ?? data['photoURL'] ?? data['avatarUrl'] ?? data['avatarURL'])?.toString(),
              );
            }
          } catch (_) {}

          if (candidate == 'admin@alfatah.edu') {
            try {
              final userEmailQuery = await _firestore
                  .collection(AppConstants.usersCollection)
                  .where('email', isEqualTo: candidate)
                  .limit(1)
                  .get();
              if (userEmailQuery.docs.isNotEmpty) {
                return AppUser.fromMap(userEmailQuery.docs.first.data(), userEmailQuery.docs.first.id);
              }
            } catch (_) {}
          }
        }
      }

      // 5. Verified primary admin account (authenticated directly via Firebase Auth email/password)
      if (inputEmail == 'admin@alfatah.edu' && !isAnonSession) {
        final adminUser = AppUser(
          uid: uid,
          name: displayName?.isNotEmpty == true ? displayName! : 'Administrator',
          email: 'admin@alfatah.edu',
          username: 'admin',
          role: AppConstants.roleAdmin,
          active: true,
          createdAt: DateTime.now(),
          photoUrl: 'https://ui-avatars.com/api/?name=Administrator&background=1D4314&color=ffffff&bold=true',
        );
        try {
          await _firestore.collection(AppConstants.usersCollection).doc(uid).set({
            'uid': uid,
            'name': adminUser.name,
            'email': adminUser.email,
            'username': adminUser.username,
            'role': AppConstants.roleAdmin,
            'active': true,
            'photoUrl': adminUser.photoUrl,
            'createdAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          await _firestore
              .collection(AppConstants.usernameLookupCollection)
              .doc('admin')
              .set(
                FirestoreService.usernameLookupPayload(
                  email: adminUser.email,
                  role: AppConstants.roleAdmin,
                  active: true,
                ),
                SetOptions(merge: true),
              );
        } catch (_) {}
        return adminUser;
      }

      return null;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('getUserProfile error');
      }
      return null;
    }
  }

  // Create Teacher Account via secondary Firebase App (Preserves Admin Session)
  Future<String> createTeacherAuthAccount(String email, String password) async {
    return _withSecondaryAuth('TeacherCreationApp', (secondaryAuth) async {
      final UserCredential credential =
          await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential.user!.uid;
    });
  }

  // Update Teacher Password via secondary Firebase App (Preserves Admin Session).
  // Returns a new authUid only if the Auth account did not exist yet and was created.
  Future<String?> updateTeacherAuthPassword({
    required String email,
    required String currentPassword,
    required String newPassword,
    bool hasAuthUid = true,
  }) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty) {
      throw Exception('Teacher email is missing.');
    }
    return _withSecondaryAuth('TeacherPasswordUpdateApp', (secondaryAuth) async {
      if (!hasAuthUid) {
        final cred = await secondaryAuth.createUserWithEmailAndPassword(
          email: cleanEmail,
          password: newPassword,
        );
        return cred.user!.uid;
      }

      if (currentPassword.isNotEmpty) {
        try {
          final cred = await secondaryAuth.signInWithEmailAndPassword(
            email: cleanEmail,
            password: currentPassword,
          );
          await cred.user!.updatePassword(newPassword);
          return null;
        } on FirebaseAuthException catch (e) {
          if (e.code == 'user-not-found') {
            final cred = await secondaryAuth.createUserWithEmailAndPassword(
              email: cleanEmail,
              password: newPassword,
            );
            return cred.user!.uid;
          }
          if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
            throw Exception(
              'Stored teacher password did not match Firebase Auth. Ask the teacher to use Forgot Password or recreate the account.',
            );
          }
          rethrow;
        }
      }

      // Legacy account without stored password in Firestore: verify if entered password
      // matches existing Auth account or create if user-not-found.
      try {
        await secondaryAuth.signInWithEmailAndPassword(
          email: cleanEmail,
          password: newPassword,
        );
        return null;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'user-not-found') {
          final cred = await secondaryAuth.createUserWithEmailAndPassword(
            email: cleanEmail,
            password: newPassword,
          );
          return cred.user!.uid;
        }
        throw Exception(
          'Profile saved, but existing Firebase Auth password cannot be overwritten without the current password. Use Password Reset or recreate the teacher.',
        );
      }
    });
  }

  Future<T> _withSecondaryAuth<T>(
    String prefix,
    Future<T> Function(FirebaseAuth secondaryAuth) action,
  ) async {
    FirebaseApp? secondaryApp;
    FirebaseAuth? secondaryAuth;
    try {
      secondaryApp = await Firebase.initializeApp(
        name: '${prefix}_${DateTime.now().millisecondsSinceEpoch}',
        options: DefaultFirebaseOptions.currentPlatform,
      );
      secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      return await action(secondaryAuth);
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthException(e));
    } finally {
      if (secondaryAuth != null) {
        try {
          await secondaryAuth.signOut();
        } catch (_) {}
      }
      if (secondaryApp != null) {
        try {
          await secondaryApp.delete();
        } catch (_) {}
      }
    }
  }

  // Sign out
  Future<void> signOut() async {
    notifyBeforeSignOut();
    FirestoreService.resetUsernameLookupSyncCache();
    await _auth.signOut();
  }

  // Password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  // Helper error message handler
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No user account found with this email address.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-email':
        return 'The email address format is invalid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'email-already-in-use':
        return 'An account already exists with this email address.';
      case 'weak-password':
        return 'Password must be at least 6 characters long.';
      default:
        return e.message ?? 'Authentication error occurred.';
    }
  }
}
