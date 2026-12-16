import 'package:cloud_firestore/cloud_firestore.dart';

/// Model representing a student achievement or award published in the
/// Al Fatah Dars showcase (`student_achievements` collection).
class StudentAchievement {
  final String id;
  final String studentName;
  final String batchName;
  final String achievementTitle;
  final String description;
  final String category;
  final String yearOrDate;
  final String photoUrl;
  final int sortOrder;
  final Timestamp createdAt;

  StudentAchievement({
    required this.id,
    required this.studentName,
    this.batchName = '',
    required this.achievementTitle,
    this.description = '',
    this.category = 'ACADEMIC',
    this.yearOrDate = '',
    this.photoUrl = '',
    this.sortOrder = 0,
    Timestamp? createdAt,
  }) : createdAt = createdAt ?? Timestamp.now();

  static const List<String> categories = [
    'ACADEMIC',
    'COMPETITION',
    'FEST',
    'PUBLICATION',
  ];

  /// Returns `'ALL'`, the 4 preset categories, and any custom categories present
  /// in [items] (uppercased, deduplicated, and sorted after presets).
  static List<String> buildFilterCategories(
    Iterable<StudentAchievement> items,
  ) {
    final custom = <String>{};
    for (final item in items) {
      final cat = item.category.trim().toUpperCase();
      if (cat.isNotEmpty && cat != 'ALL' && !categories.contains(cat)) {
        custom.add(cat);
      }
    }
    final sortedCustom = custom.toList()..sort();
    return ['ALL', ...categories, ...sortedCustom];
  }

  /// Deserializes a Firestore document snapshot into [StudentAchievement].
  factory StudentAchievement.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return StudentAchievement.fromMap(data, doc.id);
  }

  /// Deserializes a Firestore map into [StudentAchievement].
  factory StudentAchievement.fromMap(Map<String, dynamic> map, String docId) {
    Timestamp parseTimestamp(dynamic raw) {
      if (raw is Timestamp) return raw;
      if (raw is DateTime) return Timestamp.fromDate(raw);
      if (raw is String) {
        final parsed = DateTime.tryParse(raw);
        if (parsed != null) return Timestamp.fromDate(parsed);
      }
      return Timestamp.now();
    }

    final rawCategory = (map['category'] ?? 'ACADEMIC').toString().trim();

    return StudentAchievement(
      id: docId,
      studentName: (map['studentName'] ?? '').toString().trim(),
      batchName: (map['batchName'] ?? '').toString().trim(),
      achievementTitle: (map['achievementTitle'] ?? '').toString().trim(),
      description: (map['description'] ?? '').toString().trim(),
      category: rawCategory.isNotEmpty ? rawCategory.toUpperCase() : 'ACADEMIC',
      yearOrDate: (map['yearOrDate'] ?? '').toString().trim(),
      photoUrl: (map['photoUrl'] ?? map['photoURL'] ?? '').toString().trim(),
      sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
      createdAt: parseTimestamp(map['createdAt']),
    );
  }

  /// Serializes this instance for Firestore storage.
  Map<String, dynamic> toMap({bool forCreation = false}) {
    return {
      'id': id,
      'studentName': studentName.trim(),
      'batchName': batchName.trim(),
      'achievementTitle': achievementTitle.trim(),
      'description': description.trim(),
      'category': category.trim().toUpperCase(),
      'yearOrDate': yearOrDate.trim(),
      'photoUrl': photoUrl.trim(),
      'sortOrder': sortOrder,
      'createdAt': forCreation ? FieldValue.serverTimestamp() : createdAt,
      if (!forCreation) 'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  StudentAchievement copyWith({
    String? id,
    String? studentName,
    String? batchName,
    String? achievementTitle,
    String? description,
    String? category,
    String? yearOrDate,
    String? photoUrl,
    int? sortOrder,
    Timestamp? createdAt,
  }) {
    return StudentAchievement(
      id: id ?? this.id,
      studentName: studentName ?? this.studentName,
      batchName: batchName ?? this.batchName,
      achievementTitle: achievementTitle ?? this.achievementTitle,
      description: description ?? this.description,
      category: category ?? this.category,
      yearOrDate: yearOrDate ?? this.yearOrDate,
      photoUrl: photoUrl ?? this.photoUrl,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
