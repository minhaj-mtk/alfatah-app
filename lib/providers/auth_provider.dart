import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';
import '../models/student_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/seed_service.dart';

enum AuthStatus { uninitialized, authenticated, unauthenticated, loading }

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final SeedService _seedService = SeedService();

  AuthStatus _status = AuthStatus.uninitialized;
  AppUser? _currentUser;
  String? _errorMessage;

  AuthStatus get status => _status;
  AppUser? get currentUser => _currentUser;
  StudentModel? get currentStudent => _currentUser?.studentProfile;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _status == AuthStatus.authenticated && _currentUser != null;
  bool get isStudent => _currentUser?.isStudent == true;
  bool get isTeacher => _currentUser?.isTeacher == true;
  bool get isAdmin => _currentUser?.isAdmin == true;

  AuthProvider() {
    _initAuthListener();
  }

  void _initAuthListener() {
    _authService.authStateChanges.listen((User? firebaseUser) async {
      if (firebaseUser == null) {
        _currentUser = null;
        _status = AuthStatus.unauthenticated;
        notifyListeners();
      } else {
        _status = AuthStatus.loading;
        notifyListeners();

        _currentUser = await _authService.getUserProfile(
          firebaseUser.uid,
          email: firebaseUser.email,
          displayName: firebaseUser.displayName,
          isAnonymous: firebaseUser.isAnonymous,
        );
        if (_currentUser != null) {
          _status = AuthStatus.authenticated;
          if (_currentUser!.isAdmin) {
            unawaited(FirestoreService().syncUsernameLookupIfAdmin());
          }
        } else {
          _status = AuthStatus.unauthenticated;
        }
        notifyListeners();
      }
    });
  }

  /// Ensure user profile is loaded from Firestore for an authenticated Firebase user
  Future<AppUser?> ensureProfileLoaded(User firebaseUser) async {
    if (_currentUser == null || _currentUser!.uid != firebaseUser.uid) {
      _currentUser = await _authService.getUserProfile(
        firebaseUser.uid,
        email: firebaseUser.email,
        displayName: firebaseUser.displayName,
        isAnonymous: firebaseUser.isAnonymous,
      );
      _status = _currentUser != null ? AuthStatus.authenticated : AuthStatus.unauthenticated;
      notifyListeners();
    }
    return _currentUser;
  }

  Future<bool> login(String email, String password) async {
    try {
      _status = AuthStatus.loading;
      _errorMessage = null;
      notifyListeners();

      _currentUser = await _authService.signIn(email, password);
      _status = AuthStatus.authenticated;
      notifyListeners();
      if (_currentUser?.isAdmin == true) {
        unawaited(FirestoreService().syncUsernameLookupIfAdmin());
      }
      return true;
    } catch (e) {
      _status = AuthStatus.unauthenticated;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> loginStudent({
    required String identifier,
    required DateTime dob,
    String? studentId,
  }) async {
    try {
      _status = AuthStatus.loading;
      _errorMessage = null;
      notifyListeners();

      _currentUser = await _authService.signInStudent(
        identifier,
        dob,
        studentId: studentId,
      );
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } catch (e) {
      _status = AuthStatus.unauthenticated;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _authService.signOut();
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<bool> setupInitialAdmin({
    required String name,
    required String email,
    required String password,
    bool seedSampleData = false,
  }) async {
    try {
      _status = AuthStatus.loading;
      _errorMessage = null;
      notifyListeners();

      await _seedService.initializeAdminAccount(
        name: name,
        email: email,
        password: password,
      );

      final loggedIn = await login(email, password);
      if (loggedIn && seedSampleData) {
        try {
          await _seedService.seedAllCollections();
        } catch (_) {}
      }
      return loggedIn;
    } catch (e) {
      _status = AuthStatus.unauthenticated;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
