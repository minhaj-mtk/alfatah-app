import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

export '../utils/cloudinary_utils.dart';

class PickedImageResult {
  final Uint8List bytes;
  final String fileName;

  const PickedImageResult({
    required this.bytes,
    required this.fileName,
  });
}

class CloudinaryService {
  static const String cloudName = 't5mu4uog';
  static const String uploadPreset = 'student_preset';
  static const String teacherUploadPreset = 'teacher_preset';
  static const String defaultFolder = 'students';
  static const String teacherFolder = 'teachers';
  static const String uploadEndpoint =
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload';

  final ImagePicker _picker = ImagePicker();

  /// Picks an image from user device gallery (compatible with Flutter Web, Mobile & Desktop)
  Future<PickedImageResult?> pickImage({
    int maxWidth = 1200,
    int maxHeight = 1200,
    int imageQuality = 82,
    ImageSource source = ImageSource.gallery,
  }) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: maxWidth.toDouble(),
        maxHeight: maxHeight.toDouble(),
        imageQuality: imageQuality,
      );

      if (file == null) return null;

      final Uint8List bytes = await file.readAsBytes();
      return PickedImageResult(
        bytes: bytes,
        fileName: file.name.isNotEmpty ? file.name : 'teacher_photo.jpg',
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('CloudinaryService.pickImage error: $e');
      }
      rethrow;
    }
  }

  /// Uploads image bytes to Cloudinary using multipart/form-data
  /// Returns the secure_url string on success.
  Future<String> uploadImageBytes({
    required Uint8List bytes,
    String fileName = 'photo.jpg',
    String folder = defaultFolder,
    String? customPreset,
  }) async {
    try {
      final uri = Uri.parse(uploadEndpoint);
      final request = http.MultipartRequest('POST', uri);

      // Add Cloudinary unsigned upload preset and folder
      request.fields['upload_preset'] = customPreset ?? uploadPreset;
      if (folder.isNotEmpty) {
        request.fields['folder'] = folder;
      }

      // Add image file bytes
      final multipartFile = http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
      );
      request.files.add(multipartFile);

      // Send the request with 30s timeout
      final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse).timeout(const Duration(seconds: 30));

      final dynamic data = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final secureUrl = data['secure_url'] ?? data['url'];
        if (secureUrl != null && secureUrl is String && secureUrl.isNotEmpty) {
          return secureUrl;
        }
        throw Exception('Cloudinary response missing secure_url: ${response.body}');
      } else {
        final errorMsg = data is Map && data['error'] != null
            ? (data['error']['message'] ?? 'Cloudinary upload failed')
            : 'Cloudinary upload failed with status ${response.statusCode}';
        throw Exception(errorMsg);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('CloudinaryService.uploadImageBytes error: $e');
      }
      rethrow;
    }
  }

  /// Uploads teacher photo bytes to Cloudinary using 'teacher_preset'
  Future<String> uploadTeacherPhoto({
    required Uint8List bytes,
    String fileName = 'teacher_photo.jpg',
  }) {
    return uploadImageBytes(
      bytes: bytes,
      fileName: fileName,
      folder: '',
      customPreset: teacherUploadPreset,
    );
  }

  /// Picks multiple images from user device gallery (compatible with Flutter Web, Mobile & Desktop)
  Future<List<PickedImageResult>> pickMultipleImages({
    int maxWidth = 1200,
    int maxHeight = 1200,
    int imageQuality = 82,
  }) async {
    try {
      final List<XFile> files = await _picker.pickMultiImage(
        maxWidth: maxWidth.toDouble(),
        maxHeight: maxHeight.toDouble(),
        imageQuality: imageQuality,
      );

      final List<PickedImageResult> results = [];
      for (final file in files) {
        final Uint8List bytes = await file.readAsBytes();
        results.add(
          PickedImageResult(
            bytes: bytes,
            fileName: file.name.isNotEmpty ? file.name : 'event_photo.jpg',
          ),
        );
      }
      return results;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('CloudinaryService.pickMultipleImages error: $e');
      }
      rethrow;
    }
  }

  /// Uploads bytes using `student_preset` and falls back to `teacher_preset`
  /// if an unsigned preset configuration error occurs.
  Future<String> _uploadWithPresetFallback({
    required Uint8List bytes,
    required String fileName,
    required String folder,
  }) async {
    try {
      return await uploadImageBytes(
        bytes: bytes,
        fileName: fileName,
        folder: folder,
        customPreset: uploadPreset,
      );
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('preset') || msg.contains('400')) {
        return await uploadImageBytes(
          bytes: bytes,
          fileName: fileName,
          folder: folder,
          customPreset: teacherUploadPreset,
        );
      }
      rethrow;
    }
  }

  /// Uploads event photo bytes to Cloudinary into folder 'dars_assets/events'.
  /// Uses unsigned upload preset with fallback to 'teacher_preset' if needed.
  Future<String> uploadEventPhoto({
    required Uint8List bytes,
    String fileName = 'event_photo.jpg',
  }) {
    return _uploadWithPresetFallback(
      bytes: bytes,
      fileName: fileName,
      folder: 'dars_assets/events',
    );
  }

  /// Uploads student achievement photo bytes to Cloudinary into folder 'dars_assets/achievements'.
  /// Uses unsigned upload preset with fallback to 'teacher_preset' if needed.
  Future<String> uploadAchievementPhoto({
    required Uint8List bytes,
    String fileName = 'achievement_photo.jpg',
  }) {
    return _uploadWithPresetFallback(
      bytes: bytes,
      fileName: fileName,
      folder: 'dars_assets/achievements',
    );
  }

  /// Convenience helper to pick and upload in a single call
  Future<String?> pickAndUploadImage({String folder = defaultFolder}) async {
    final picked = await pickImage();
    if (picked == null) return null;
    return await uploadImageBytes(
      bytes: picked.bytes,
      fileName: picked.fileName,
      folder: folder,
    );
  }
}
