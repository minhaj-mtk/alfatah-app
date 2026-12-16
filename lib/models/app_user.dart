import 'package:cloud_firestore/cloud_firestore.dart';
import 'student_model.dart';

class AppUser {
  final String uid;
  final String name;
  final String email;
  final String username;
  final String phone;
  final String role; // 'admin', 'teacher', or 'student'
  final bool active;
  final DateTime createdAt;
  final String? studentId;
  final StudentModel? studentProfile;
  final String? photoUrl;

  AppUser({
    required this.uid,
    required this.name,
    required this.email,
    this.username = '',
    this.phone = '',
    required this.role,
    this.active = true,
    required this.createdAt,
    this.studentId,
    this.studentProfile,
    this.photoUrl,
  });

  bool get isAdmin => role == 'admin';
  bool get isTeacher => role == 'teacher';
  bool get isStudent => role == 'student';
  String get displayUsername => username.isNotEmpty ? username : (email.isNotEmpty ? email.split('@').first : '');

  factory AppUser.fromMap(Map<String, dynamic> map, String docId, {StudentModel? studentProfile}) {
    final emailVal = map['email'] ?? '';
    final rawUsername = map['username'] ?? '';
    return AppUser(
      uid: docId,
      name: map['name'] ?? '',
      email: emailVal,
      username: rawUsername.isNotEmpty ? rawUsername : (emailVal.isNotEmpty ? emailVal.split('@').first : ''),
      phone: map['phone'] ?? '',
      role: map['role'] ?? 'teacher',
      active: map['active'] ?? true,
      studentId: map['studentId'],
      studentProfile: studentProfile,
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      photoUrl: map['photoUrl'] ?? map['photoURL'] ?? map['avatarUrl'] ?? map['avatarURL'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'username': username.isNotEmpty ? username : displayUsername,
      'phone': phone,
      'role': role,
      'active': active,
      if (studentId != null) 'studentId': studentId,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (photoUrl != null) 'avatarUrl': photoUrl,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  AppUser copyWith({
    String? name,
    String? email,
    String? username,
    String? phone,
    String? role,
    bool? active,
    String? studentId,
    StudentModel? studentProfile,
    String? photoUrl,
  }) {
    return AppUser(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      username: username ?? this.username,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      active: active ?? this.active,
      createdAt: createdAt,
      studentId: studentId ?? this.studentId,
      studentProfile: studentProfile ?? this.studentProfile,
      photoUrl: photoUrl ?? this.photoUrl,
    );
  }
}
