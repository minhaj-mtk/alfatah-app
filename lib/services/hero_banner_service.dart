import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../core/constants.dart';
import '../models/hero_banner_model.dart';

String _encodeBase64Isolate(Uint8List bytes) => base64Encode(bytes);

class BannerVideoTooLargeException implements Exception {
  final int sizeBytes;
  final int maxBytes;

  const BannerVideoTooLargeException({
    required this.sizeBytes,
    required this.maxBytes,
  });

  double get sizeMb => sizeBytes / (1024 * 1024);
  double get maxMb => maxBytes / (1024 * 1024);

  @override
  String toString() =>
      'Selected video is ${sizeMb.toStringAsFixed(1)} MB (limit: ${maxMb.toStringAsFixed(0)} MB). Please choose a compressed 5–15s MP4 clip.';
}

class PickedBannerVideo {
  final Uint8List bytes;
  final String fileName;
  final int sizeBytes;

  const PickedBannerVideo({
    required this.bytes,
    required this.fileName,
    required this.sizeBytes,
  });

  double get sizeMb => sizeBytes / (1024 * 1024);
}

class _UploadCredentials {
  final String token;
  final String owner;
  final String repo;

  const _UploadCredentials({
    required this.token,
    required this.owner,
    required this.repo,
  });
}

class HeroBannerService {
  static const String uploadBrokerUrl =
      'https://al-fatah-erp.vercel.app/api/upload-banner';
  static const String _uploadSecret = 'alfatah2026upload';
  static const int maxVideoBytes = 20 * 1024 * 1024; // 20 MB

  static const List<String> defaultBuiltInVideoUrls = [
    'https://res.cloudinary.com/t5mu4uog/video/upload/v1791746446/xoumcynnleugjjh1spez.mp4',
    'https://res.cloudinary.com/t5mu4uog/video/upload/v1791746444/kkd1jlx3hkfhm3fvy4cq.mp4',
    'https://res.cloudinary.com/t5mu4uog/video/upload/v1791746437/gfwfw2kqnic0flcskoad.mp4',
    'https://res.cloudinary.com/t5mu4uog/video/upload/v1791746429/gx4vnfouvwpj4m8nhmky.mp4',
  ];

  final FirebaseFirestore _db;
  final ImagePicker _picker;
  final Dio _dio;

  HeroBannerService({
    FirebaseFirestore? firestore,
    ImagePicker? picker,
    Dio? dio,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _picker = picker ?? ImagePicker(),
        _dio = dio ??
            Dio(
              BaseOptions(
                // On Flutter Web (XHR), Dio keeps connectTimeout active until response headers arrive,
                // which includes the entire upload transfer time for multi-megabyte Base64 payloads.
                connectTimeout: const Duration(minutes: 5),
                sendTimeout: const Duration(minutes: 5),
                receiveTimeout: const Duration(minutes: 3),
              ),
            );

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection(AppConstants.heroBannersCollection);

  /// Real-time stream of `hero_banners` ordered by `order` asc, `createdAt` asc.
  Stream<List<HeroBannerModel>> streamBanners({bool activeOnly = false}) {
    return _collection
        .orderBy('order', descending: false)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => HeroBannerModel.fromFirestore(doc))
          .where((b) => !activeOnly || (b.isActive && b.hasVideo))
          .toList();
      list.sort((a, b) {
        final cmp = a.order.compareTo(b.order);
        if (cmp != 0) return cmp;
        return a.createdAt.compareTo(b.createdAt);
      });
      return list;
    });
  }

  /// Picks a video from device gallery/files (Web & Android/iOS compatible)
  /// and enforces the 20 MB maximum size limit.
  Future<PickedBannerVideo?> pickVideo() async {
    final XFile? file = await _picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return null;

    final Uint8List bytes = await file.readAsBytes();
    if (bytes.length > maxVideoBytes) {
      throw BannerVideoTooLargeException(
        sizeBytes: bytes.length,
        maxBytes: maxVideoBytes,
      );
    }

    final cleanName = file.name.trim().isNotEmpty
        ? file.name.trim()
        : 'banner_${DateTime.now().millisecondsSinceEpoch}.mp4';

    return PickedBannerVideo(
      bytes: bytes,
      fileName: cleanName,
      sizeBytes: bytes.length,
    );
  }

  /// Sanitizes an arbitrary filename into `timestamp_cleanName.mp4`.
  static String sanitizeVideoFileName(String rawName) {
    final baseName = rawName
        .split(RegExp(r'[/\\]'))
        .last
        .replaceFirst(RegExp(r'\.[^.]+$'), '');
    final clean = baseName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final truncated = clean.length > 60 ? clean.substring(0, 60) : clean;
    final finalBase = truncated.isNotEmpty ? truncated : 'banner_video';
    return '${DateTime.now().millisecondsSinceEpoch}_$finalBase.mp4';
  }

  Future<_UploadCredentials> _fetchUploadCredentials() async {
    try {
      final response = await _dio.post<dynamic>(
        uploadBrokerUrl,
        data: '{}',
        options: Options(
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'x-upload-secret': _uploadSecret,
          },
          responseType: ResponseType.json,
        ),
      );

      final dynamic rawData = response.data;
      if (rawData is String) {
        final trimmed = rawData.trimLeft();
        if (trimmed.startsWith('<!DOCTYPE') || trimmed.startsWith('<html')) {
          throw Exception(
            'Upload API route returned HTML instead of JSON. Please ensure vercel.json and api/upload-banner.js are deployed to Vercel.',
          );
        }
      }

      final dynamic data = rawData is String ? jsonDecode(rawData) : rawData;
      if (data is Map && data['success'] == true) {
        final token = (data['token'] ?? '').toString().trim();
        final owner = (data['owner'] ?? '').toString().trim();
        final repo = (data['repo'] ?? '').toString().trim();
        if (token.isNotEmpty && owner.isNotEmpty && repo.isNotEmpty) {
          return _UploadCredentials(token: token, owner: owner, repo: repo);
        }
      }

      final errMsg = data is Map && data['error'] != null
          ? data['error'].toString()
          : 'Upload broker response was missing repository credentials.';
      throw Exception(errMsg);
    } on DioException catch (e) {
      throw Exception(_formatDioError(e, isBroker: true));
    }
  }

  /// Fetches temporary upload credentials in memory from `/api/upload-banner`
  /// (tiny request that never hits Vercel's 4.5 MB limit) and uploads the
  /// Base64 video directly to GitHub Contents API, returning the jsDelivr CDN URL.
  Future<String> uploadBannerVideo({
    required String fileName,
    required Uint8List bytes,
    void Function(double? progress, String statusText)? onProgress,
  }) async {
    if (bytes.length > maxVideoBytes) {
      throw BannerVideoTooLargeException(
        sizeBytes: bytes.length,
        maxBytes: maxVideoBytes,
      );
    }

    onProgress?.call(0.05, 'Authorizing upload with server...');
    final creds = await _fetchUploadCredentials();

    onProgress?.call(0.10, 'Preparing compressed video for upload...');
    final String base64Content = kIsWeb
        ? base64Encode(bytes)
        : await compute(_encodeBase64Isolate, bytes);

    final safeFileName = sanitizeVideoFileName(fileName);
    final targetPath = 'banner-videos/$safeFileName';
    final githubUrl =
        'https://api.github.com/repos/${Uri.encodeComponent(creds.owner)}/${Uri.encodeComponent(creds.repo)}/contents/$targetPath';

    onProgress?.call(0.15, 'Uploading video to GitHub CDN...');

    try {
      final payload = jsonEncode(<String, dynamic>{
        'message': 'chore(banners): upload banner video $safeFileName',
        'content': base64Content,
        'branch': 'main',
      });

      final githubHeaders = <String, String>{
        'Authorization': 'Bearer ${creds.token}',
        'Content-Type': 'application/json',
        // Browsers forbid overriding User-Agent and reject extra preflight headers.
        if (!kIsWeb) 'Accept': 'application/vnd.github+json',
        if (!kIsWeb) 'User-Agent': 'al-fatah-erp-banner-uploader',
      };

      await _dio.put<dynamic>(
        githubUrl,
        data: payload,
        options: Options(
          headers: githubHeaders,
          responseType: ResponseType.json,
        ),
        onSendProgress: (sent, total) {
          if (total > 0) {
            final ratio = (sent / total).clamp(0.0, 1.0);
            if (ratio >= 0.99) {
              onProgress?.call(null, 'Finalizing jsDelivr CDN link...');
            } else {
              final pct = (ratio * 100).round();
              onProgress?.call(
                0.15 + (ratio * 0.80),
                'Uploading to GitHub CDN... $pct%',
              );
            }
          }
        },
      );

      onProgress?.call(1.0, 'Upload complete!');
      return 'https://cdn.jsdelivr.net/gh/${creds.owner}/${creds.repo}@main/$targetPath';
    } on DioException catch (e) {
      throw Exception(_formatDioError(e, isBroker: false));
    }
  }

  String _formatDioError(DioException e, {required bool isBroker}) {
    final status = e.response?.statusCode;
    final respData = e.response?.data;
    String? serverMessage;

    if (respData is Map) {
      serverMessage =
          (respData['error'] ?? respData['message'])?.toString().trim();
    } else if (respData is String && respData.trim().isNotEmpty) {
      final trimmed = respData.trimLeft();
      if (trimmed.startsWith('<!DOCTYPE') || trimmed.startsWith('<html')) {
        return 'Upload endpoint returned HTML instead of JSON. Ensure vercel.json and api/upload-banner.js are pushed and deployed.';
      }
      try {
        final parsed = jsonDecode(respData);
        if (parsed is Map) {
          serverMessage =
              (parsed['error'] ?? parsed['message'])?.toString().trim();
        }
      } catch (_) {}
    }

    if (isBroker && status == 401) {
      return 'Upload secret rejected (401 Unauthorized). Check UPLOAD_SECRET on Vercel.';
    }
    if (!isBroker && (status == 401 || status == 403)) {
      return 'GitHub upload denied ($status). Verify GITHUB_TOKEN has Contents Read & Write permission.';
    }
    if (!isBroker && status == 422) {
      return serverMessage != null && serverMessage.isNotEmpty
          ? 'GitHub rejected upload (422): $serverMessage'
          : 'GitHub rejected upload (422). Ensure the main branch exists in the repository.';
    }
    if (serverMessage != null && serverMessage.isNotEmpty) {
      return serverMessage;
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return isBroker
          ? 'Timed out connecting to upload server. Check your internet connection and try again.'
          : 'Video upload timed out before GitHub finished saving. Check your connection or try a slightly smaller MP4 clip.';
    }
    if (e.type == DioExceptionType.connectionError) {
      return isBroker
          ? 'Could not reach upload API (CORS or network error). Ensure vercel.json and api/upload-banner.js are deployed on Vercel.'
          : 'Network or CORS error while uploading directly to GitHub.';
    }
    return e.message ?? 'Network error during banner upload.';
  }

  Future<String> addBanner(HeroBannerModel banner) async {
    final docRef = banner.id.isNotEmpty
        ? _collection.doc(banner.id)
        : _collection.doc();
    final toSave = banner.copyWith(id: docRef.id);
    await docRef.set(toSave.toMap(forCreation: true));
    return docRef.id;
  }

  Future<void> updateBanner(HeroBannerModel banner) async {
    await _collection
        .doc(banner.id)
        .set(banner.toMap(), SetOptions(merge: true));
  }

  Future<void> deleteBanner(String bannerId) async {
    await _collection.doc(bannerId).delete();
  }
}
