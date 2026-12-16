import 'package:cloud_firestore/cloud_firestore.dart';

class HeroBannerModel {
  final String id;
  final String badge;
  final String title;
  final String subtitle;
  final String videoUrl;
  final int order;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const HeroBannerModel({
    required this.id,
    this.badge = 'AL FATAH DARS',
    this.title = 'AL FATAH INTEGRATED DARS',
    this.subtitle = 'Masjidul Fatah, Pulamanthole',
    required this.videoUrl,
    this.order = 0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasVideo => videoUrl.trim().isNotEmpty;

  String? get youtubeVideoId => extractYouTubeId(videoUrl);

  bool get isYouTube => youtubeVideoId != null;

  bool get isJsDelivr => videoUrl.contains('cdn.jsdelivr.net');

  String get sourceLabel {
    final trimmed = videoUrl.trim().toLowerCase();
    if (trimmed.contains('cdn.jsdelivr.net')) return 'jsDelivr CDN';
    if (trimmed.contains('res.cloudinary.com')) return 'Cloudinary Video';
    if (isYouTube) return 'YouTube Link';
    return 'Direct Video';
  }

  /// Extracts an 11-character YouTube video ID from watch, shorts, embed, or youtu.be URLs.
  static String? extractYouTubeId(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    final host = uri.host.toLowerCase();

    if (host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
      final candidate = uri.pathSegments.first.trim();
      return candidate.isNotEmpty ? candidate : null;
    }

    if (host.contains('youtube.com')) {
      final vParam = uri.queryParameters['v']?.trim();
      if (vParam != null && vParam.isNotEmpty) return vParam;

      if (uri.pathSegments.length >= 2 &&
          (uri.pathSegments.first == 'embed' ||
              uri.pathSegments.first == 'shorts' ||
              uri.pathSegments.first == 'live')) {
        final candidate = uri.pathSegments[1].trim();
        return candidate.isNotEmpty ? candidate : null;
      }
    }
    return null;
  }

  factory HeroBannerModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return HeroBannerModel.fromMap(doc.data() ?? const {}, doc.id);
  }

  factory HeroBannerModel.fromMap(Map<String, dynamic> map, String docId) {
    final createdRaw = map['createdAt'];
    final updatedRaw = map['updatedAt'];
    return HeroBannerModel(
      id: docId,
      badge: (map['badge'] ?? 'AL FATAH DARS').toString().trim(),
      title: (map['title'] ?? 'AL FATAH INTEGRATED DARS').toString().trim(),
      subtitle:
          (map['subtitle'] ?? 'Masjidul Fatah, Pulamanthole').toString().trim(),
      videoUrl: (map['videoUrl'] ?? map['url'] ?? '').toString().trim(),
      order: (map['order'] as num?)?.toInt() ?? 0,
      isActive: map['isActive'] is bool ? map['isActive'] as bool : true,
      createdAt:
          createdRaw is Timestamp ? createdRaw.toDate() : DateTime.now(),
      updatedAt:
          updatedRaw is Timestamp ? updatedRaw.toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap({bool forCreation = false}) {
    final map = <String, dynamic>{
      'id': id,
      'badge': badge.trim(),
      'title': title.trim(),
      'subtitle': subtitle.trim(),
      'videoUrl': videoUrl.trim(),
      'order': order,
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (forCreation) {
      map['createdAt'] = FieldValue.serverTimestamp();
    } else {
      map['createdAt'] = Timestamp.fromDate(createdAt);
    }
    return map;
  }

  HeroBannerModel copyWith({
    String? id,
    String? badge,
    String? title,
    String? subtitle,
    String? videoUrl,
    int? order,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return HeroBannerModel(
      id: id ?? this.id,
      badge: badge ?? this.badge,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      videoUrl: videoUrl ?? this.videoUrl,
      order: order ?? this.order,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
