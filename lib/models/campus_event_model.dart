import 'package:cloud_firestore/cloud_firestore.dart';

class CampusEventModel {
  final String id;
  final String title;
  final String category;
  final String dateTimeText;
  final String venue;
  final String shortHighlight;
  final String statusBadge;
  final String description;
  final List<String> highlights;
  final List<String> scheduleItems;
  final List<String> imageUrls;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CampusEventModel({
    required this.id,
    required this.title,
    required this.category,
    required this.dateTimeText,
    required this.venue,
    this.shortHighlight = '',
    this.statusBadge = 'Open for All',
    required this.description,
    this.highlights = const [],
    this.scheduleItems = const [],
    this.imageUrls = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  factory CampusEventModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CampusEventModel.fromMap(data, doc.id);
  }

  factory CampusEventModel.fromMap(Map<String, dynamic> map, String id) {
    List<String> parseStringList(dynamic raw) {
      if (raw is List) {
        return raw
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList();
      }
      return [];
    }

    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
      return DateTime.now();
    }

    return CampusEventModel(
      id: id,
      title: (map['title'] ?? '').toString(),
      category: (map['category'] ?? 'EVENT').toString(),
      dateTimeText: (map['dateTimeText'] ?? map['date'] ?? '').toString(),
      venue: (map['venue'] ?? '').toString(),
      shortHighlight: (map['shortHighlight'] ?? '').toString(),
      statusBadge: (map['statusBadge'] ?? 'Open for All').toString(),
      description: (map['description'] ?? '').toString(),
      highlights: parseStringList(map['highlights']),
      scheduleItems: parseStringList(map['scheduleItems']),
      imageUrls: parseStringList(map['imageUrls']),
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'category': category,
      'dateTimeText': dateTimeText,
      'venue': venue,
      'shortHighlight': shortHighlight,
      'statusBadge': statusBadge,
      'description': description,
      'highlights': highlights,
      'scheduleItems': scheduleItems,
      'imageUrls': imageUrls,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  CampusEventModel copyWith({
    String? id,
    String? title,
    String? category,
    String? dateTimeText,
    String? venue,
    String? shortHighlight,
    String? statusBadge,
    String? description,
    List<String>? highlights,
    List<String>? scheduleItems,
    List<String>? imageUrls,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CampusEventModel(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      dateTimeText: dateTimeText ?? this.dateTimeText,
      venue: venue ?? this.venue,
      shortHighlight: shortHighlight ?? this.shortHighlight,
      statusBadge: statusBadge ?? this.statusBadge,
      description: description ?? this.description,
      highlights: highlights ?? this.highlights,
      scheduleItems: scheduleItems ?? this.scheduleItems,
      imageUrls: imageUrls ?? this.imageUrls,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
