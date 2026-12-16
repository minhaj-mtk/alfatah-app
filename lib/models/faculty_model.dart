import 'package:cloud_firestore/cloud_firestore.dart';

class FacultyModel {
  final String facultyId;
  final String name;
  final String designation; // e.g., 'Chief Instructor', 'Senior Mudarris', 'Dean of Academics'
  final String qualification; // e.g., 'M.A. Islamic Studies, Al-Alimiyyah'
  final String specialization; // e.g., 'Islamic Jurisprudence (Fiqh) & Quran Tajweed'
  final String bio;
  final String? photoUrl;
  final String phone;
  final String email;
  final int order;
  final String status; // 'active' or 'inactive'
  final DateTime createdAt;

  const FacultyModel({
    required this.facultyId,
    required this.name,
    required this.designation,
    this.qualification = '',
    this.specialization = '',
    this.bio = '',
    this.photoUrl,
    this.phone = '',
    this.email = '',
    this.order = 0,
    this.status = 'active',
    required this.createdAt,
  });

  bool get isActive => status == 'active';

  factory FacultyModel.fromMap(Map<String, dynamic> map, String docId) {
    return FacultyModel(
      facultyId: docId,
      name: map['name'] ?? '',
      designation: map['designation'] ?? map['role'] ?? 'Instructor',
      qualification: map['qualification'] ?? '',
      specialization: map['specialization'] ?? map['subject'] ?? '',
      bio: map['bio'] ?? '',
      photoUrl: map['photoUrl'] ?? map['photoURL'],
      phone: map['phone'] ?? '',
      email: map['email'] ?? '',
      order: (map['order'] as num?)?.toInt() ?? 0,
      status: map['status'] ?? 'active',
      createdAt: map['createdAt'] != null && map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap({bool forCreation = false}) {
    final map = <String, dynamic>{
      'facultyId': facultyId,
      'name': name,
      'designation': designation,
      'qualification': qualification,
      'specialization': specialization,
      'bio': bio,
      'photoUrl': photoUrl,
      'phone': phone,
      'email': email,
      'order': order,
      'status': status,
    };
    if (forCreation) {
      map['createdAt'] = FieldValue.serverTimestamp();
    } else {
      map['createdAt'] = Timestamp.fromDate(createdAt);
    }
    return map;
  }

  FacultyModel copyWith({
    String? name,
    String? designation,
    String? qualification,
    String? specialization,
    String? bio,
    String? photoUrl,
    String? phone,
    String? email,
    int? order,
    String? status,
    bool clearPhoto = false,
  }) {
    return FacultyModel(
      facultyId: facultyId,
      name: name ?? this.name,
      designation: designation ?? this.designation,
      qualification: qualification ?? this.qualification,
      specialization: specialization ?? this.specialization,
      bio: bio ?? this.bio,
      photoUrl: clearPhoto ? null : (photoUrl ?? this.photoUrl),
      phone: phone ?? this.phone,
      email: email ?? this.email,
      order: order ?? this.order,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }
}
