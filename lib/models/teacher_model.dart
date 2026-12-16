import 'package:cloud_firestore/cloud_firestore.dart';

class TeacherModel {
  final String teacherId;
  final String name;
  final String email;
  final String phone;
  final String username;
  final String password;
  final String authUid;
  final String status; // 'active' or 'inactive'
  final DateTime createdAt;

  final String? photoUrl;

  TeacherModel({
    required this.teacherId,
    required this.name,
    required this.email,
    this.phone = '',
    this.username = '',
    this.password = '',
    required this.authUid,
    this.status = 'active',
    required this.createdAt,
    this.photoUrl,
  });

  bool get isActive => status == 'active';

  String get displayUsername => username.isNotEmpty ? username : email.split('@').first;

  factory TeacherModel.fromMap(Map<String, dynamic> map, String docId) {
    final emailVal = map['email'] ?? '';
    final rawUsername = map['username'] ?? '';
    return TeacherModel(
      teacherId: docId,
      name: map['name'] ?? '',
      email: emailVal,
      phone: map['phone'] ?? '',
      username: rawUsername.isNotEmpty ? rawUsername : (emailVal.isNotEmpty ? emailVal.split('@').first : ''),
      password: map['password'] ?? '',
      authUid: map['authUid'] ?? '',
      status: map['status'] ?? 'active',
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      photoUrl: map['photoUrl'] ?? map['photoURL'] ?? map['avatarUrl'] ?? map['avatarURL'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'teacherId': teacherId,
      'name': name,
      'email': email,
      'phone': phone,
      'username': username.isNotEmpty ? username : displayUsername,
      if (password.isNotEmpty) 'password': password,
      'authUid': authUid,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
      'photoUrl': photoUrl,
      if (photoUrl != null) 'avatarUrl': photoUrl,
    };
  }

  TeacherModel copyWith({
    String? name,
    String? email,
    String? phone,
    String? username,
    String? password,
    String? authUid,
    String? status,
    String? photoUrl,
    bool clearPhoto = false,
  }) {
    return TeacherModel(
      teacherId: teacherId,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      username: username ?? this.username,
      password: password ?? this.password,
      authUid: authUid ?? this.authUid,
      status: status ?? this.status,
      createdAt: createdAt,
      photoUrl: clearPhoto ? null : (photoUrl ?? this.photoUrl),
    );
  }
}
