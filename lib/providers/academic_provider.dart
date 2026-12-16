import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/teacher_model.dart';
import '../models/batch_model.dart';
import '../models/student_model.dart';
import '../models/class_model.dart';
import '../models/faculty_model.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';

class AcademicProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();

  List<TeacherModel> _teachers = [];
  List<BatchModel> _batches = [];
  List<StudentModel> _students = [];
  List<ClassModel> _classes = [];
  List<FacultyModel> _faculty = [];

  bool _isLoading = false;
  String? _errorMessage;

  // Stream Subscriptions
  StreamSubscription<User?>? _authSub;
  StreamSubscription? _teacherSub;
  StreamSubscription? _batchSub;
  StreamSubscription? _studentSub;
  StreamSubscription? _classSub;
  StreamSubscription? _facultySub;
  VoidCallback? _unregisterBeforeSignOut;

  List<TeacherModel> get teachers => _teachers;
  List<BatchModel> get batches => _batches;
  List<StudentModel> get students => _students;
  List<ClassModel> get classes => _classes;
  List<FacultyModel> get faculty => _faculty;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  AcademicProvider() {
    listenToAllData();
  }

  void listenToAllData() {
    _batchSub?.cancel();
    _batchSub = _firestoreService.getBatchesStream().listen(
      (data) {
        _batches = data;
        notifyListeners();
      },
      onError: (_) {},
    );

    _facultySub?.cancel();
    _facultySub = _firestoreService.getFacultyStream().listen(
      (data) {
        _faculty = data;
        notifyListeners();
      },
      onError: (_) {},
    );

    try {
      _unregisterBeforeSignOut?.call();
      _unregisterBeforeSignOut = AuthService.registerBeforeSignOut(() {
        _syncProtectedStreams(null);
      });
      _syncProtectedStreams(FirebaseAuth.instance.currentUser);
      _authSub?.cancel();
      _authSub = FirebaseAuth.instance.authStateChanges().listen(
        _syncProtectedStreams,
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _syncProtectedStreams(User? user) {
    _teacherSub?.cancel();
    _teacherSub = null;
    _studentSub?.cancel();
    _studentSub = null;
    _classSub?.cancel();
    _classSub = null;

    if (user == null) {
      _teachers = [];
      _students = [];
      _classes = [];
      _isLoading = false;
      notifyListeners();
      return;
    }

    _classSub = _firestoreService.getClassesStream().listen(
      (data) {
        final sorted = List<ClassModel>.from(data)
          ..sort(ClassModel.compareByStartTime);
        _classes = sorted;
        notifyListeners();
      },
      onError: (_) {},
    );

    if (!user.isAnonymous) {
      _isLoading = true;
      _studentSub = _firestoreService.getStudentsStream().listen(
        (data) {
          _students = List<StudentModel>.from(data)
            ..sort(StudentModel.compareByRollNumber);
          _isLoading = false;
          notifyListeners();
          _firestoreService.syncStudentLookupsIfAdmin();
        },
        onError: (_) {
          _isLoading = false;
          notifyListeners();
        },
      );

      _teacherSub = _firestoreService.getTeachersStream().listen(
        (data) {
          _teachers = data;
          notifyListeners();
        },
        onError: (_) {},
      );
    } else {
      _students = [];
      _teachers = [];
      _isLoading = false;
      notifyListeners();
    }
  }

  // ==================== TEACHER METHODS ====================
  Future<bool> createTeacher({
    required String name,
    required String email,
    required String password,
    String username = '',
    String phone = '',
    String? photoUrl,
    String? teacherId,
  }) async {
    try {
      _errorMessage = null;
      _isLoading = true;
      notifyListeners();

      // If email doesn't have @ (e.g. only username given), create consistent email
      String effectiveEmail = email.trim();
      final rawCandidate = username.trim().isNotEmpty
          ? username
          : (effectiveEmail.contains('@')
              ? effectiveEmail.split('@').first
              : effectiveEmail);
      final normalized = FirestoreService.normalizeUsernameKey(rawCandidate);
      final effectiveUsername = normalized.isNotEmpty
          ? normalized
          : rawCandidate.trim().toLowerCase();

      if (!effectiveEmail.contains('@')) {
        effectiveEmail = '$effectiveUsername@alfatah.edu';
      }

      // Create Firebase auth user via secondary app
      final String authUid = await _authService.createTeacherAuthAccount(effectiveEmail, password);

      final TeacherModel teacher = TeacherModel(
        teacherId: teacherId ?? '',
        name: name.trim(),
        email: effectiveEmail,
        phone: phone.trim(),
        username: effectiveUsername,
        password: password,
        authUid: authUid,
        status: 'active',
        createdAt: DateTime.now(),
        photoUrl: photoUrl,
      );

      await _firestoreService.addTeacher(teacher);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateTeacher(TeacherModel teacher) async {
    try {
      _errorMessage = null;
      await _firestoreService.updateTeacher(teacher);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateTeacherCredentials({
    required TeacherModel teacher,
    required String previousPassword,
    required String newPassword,
  }) async {
    try {
      _errorMessage = null;
      await _firestoreService.updateTeacher(teacher);

      final trimmedNew = newPassword;
      if (trimmedNew.isNotEmpty && trimmedNew != previousPassword) {
        final newAuthUid = await _authService.updateTeacherAuthPassword(
          email: teacher.email,
          currentPassword: previousPassword,
          newPassword: trimmedNew,
          hasAuthUid: teacher.authUid.isNotEmpty,
        );
        await _firestoreService.updateTeacher(
          teacher.copyWith(
            password: trimmedNew,
            authUid: newAuthUid ?? teacher.authUid,
          ),
        );
      }
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleTeacherStatus(TeacherModel teacher) async {
    final updated = teacher.copyWith(
      status: teacher.isActive ? 'inactive' : 'active',
    );
    return updateTeacher(updated);
  }

  Future<bool> deleteTeacher(TeacherModel teacher) async {
    try {
      await _firestoreService.deleteTeacher(
        teacher.teacherId,
        teacher.authUid,
        username: teacher.username.isNotEmpty ? teacher.username : teacher.displayUsername,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  // ==================== BATCH METHODS ====================
  Future<bool> createBatch({
    required String batchName,
    required String batchNumber,
    required String courseName,
    String startDate = '',
    String endDate = '',
  }) async {
    try {
      _errorMessage = null;
      final BatchModel batch = BatchModel(
        batchId: '',
        batchName: batchName.trim(),
        batchNumber: batchNumber.trim(),
        courseName: courseName.trim(),
        startDate: startDate,
        endDate: endDate,
        status: 'active',
        createdAt: DateTime.now(),
      );
      await _firestoreService.addBatch(batch);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateBatch(BatchModel batch) async {
    try {
      await _firestoreService.updateBatch(batch);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteBatch(String batchId) async {
    try {
      await _firestoreService.deleteBatch(batchId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  // ==================== STUDENT METHODS ====================
  Future<String> getNextRegisterNumber() async {
    return await _firestoreService.getNextRegisterNumberPreview();
  }

  Future<bool> createStudent({
    required String name,
    required String rollNumber,
    required String batchId,
    required String batchName,
    DateTime? dob,
    String place = '',
    String phone = '',
    String email = '',
    String photoUrl = '',
  }) async {
    try {
      _errorMessage = null;
      final StudentModel student = StudentModel(
        studentId: '',
        name: name.trim(),
        rollNumber: rollNumber.trim(),
        batchId: batchId,
        batchName: batchName,
        place: place.trim(),
        phone: phone.trim(),
        email: email.trim(),
        dob: dob,
        photoUrl: photoUrl.trim(),
        status: 'active',
        createdAt: DateTime.now(),
      );
      await _firestoreService.addStudent(student);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateStudent(StudentModel student) async {
    try {
      _errorMessage = null;
      await _firestoreService.updateStudent(student);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteStudent(String studentId) async {
    try {
      _errorMessage = null;
      await _firestoreService.deleteStudent(studentId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<int> deleteDemoStudents() async {
    try {
      _errorMessage = null;
      final count = await _firestoreService.deleteDemoStudents();
      return count;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return 0;
    }
  }

  Future<int> deleteAllStudents() async {
    try {
      _errorMessage = null;
      final count = await _firestoreService.deleteAllStudents();
      return count;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return 0;
    }
  }

  // ==================== CLASS METHODS ====================
  Future<bool> createClass({
    required String className,
    required String subject,
    required String teacherId,
    required String teacherName,
    required String batchId,
    required String batchName,
    required String batchNumber,
    String day = '',
    List<String> days = const [],
    String date = '',
    required String startTime,
    required String endTime,
    String room = '',
    String description = '',
  }) async {
    try {
      _errorMessage = null;
      final ClassModel classModel = ClassModel(
        classId: '',
        className: className.trim(),
        subject: subject.trim(),
        teacherId: teacherId,
        teacherName: teacherName.trim(),
        batchId: batchId,
        batchName: batchName,
        batchNumber: batchNumber,
        day: day,
        days: days,
        date: date,
        startTime: startTime,
        endTime: endTime,
        room: room.trim(),
        description: description.trim(),
        createdAt: DateTime.now(),
      );
      await _firestoreService.addClass(classModel);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateClass(ClassModel classModel) async {
    try {
      await _firestoreService.updateClass(classModel);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteClass(String classId) async {
    try {
      await _firestoreService.deleteClass(classId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  // ==================== FACULTY METHODS ====================
  Future<bool> addFaculty(FacultyModel faculty) async {
    try {
      _errorMessage = null;
      await _firestoreService.addFaculty(faculty);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateFaculty(FacultyModel faculty) async {
    try {
      _errorMessage = null;
      await _firestoreService.updateFaculty(faculty);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteFaculty(String facultyId) async {
    try {
      _errorMessage = null;
      await _firestoreService.deleteFaculty(facultyId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _unregisterBeforeSignOut?.call();
    _authSub?.cancel();
    _teacherSub?.cancel();
    _batchSub?.cancel();
    _studentSub?.cancel();
    _classSub?.cancel();
    _facultySub?.cancel();
    super.dispose();
  }
}
