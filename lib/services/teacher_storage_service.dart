import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

class PickedTeacherPhoto {
  final Uint8List bytes;
  final String fileName;
  final XFile file;

  const PickedTeacherPhoto({
    required this.bytes,
    required this.fileName,
    required this.file,
  });
}

class TeacherStorageService {
  final FirebaseStorage _storage;
  final ImagePicker _picker;

  TeacherStorageService({
    FirebaseStorage? storage,
    ImagePicker? picker,
  })  : _storage = storage ?? FirebaseStorage.instance,
        _picker = picker ?? ImagePicker();

  /// Picks an image from camera or gallery with compression (maxWidth: 1200, maxHeight: 1200, imageQuality: 82)
  /// Safe for both Flutter Web and Mobile/Desktop platforms.
  Future<PickedTeacherPhoto?> pickImage({
    required ImageSource source,
    int maxWidth = 1200,
    int maxHeight = 1200,
    int imageQuality = 82,
  }) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: maxWidth.toDouble(),
        maxHeight: maxHeight.toDouble(),
        imageQuality: imageQuality,
      );

      if (pickedFile == null) return null;

      final Uint8List bytes = await pickedFile.readAsBytes();
      final String name = pickedFile.name.isNotEmpty
          ? pickedFile.name
          : 'teacher_${DateTime.now().millisecondsSinceEpoch}.jpg';

      return PickedTeacherPhoto(
        bytes: bytes,
        fileName: name,
        file: pickedFile,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('TeacherStorageService.pickImage error: $e');
      }
      rethrow;
    }
  }

  /// Uploads photo bytes to Firebase Storage under `teacher_profiles/{teacherId}.jpg`.
  /// Uses [putData] which is safe for Flutter Web, Mobile, and Desktop without dart:io File dependency.
  /// Returns the public download URL string.
  Future<String> uploadTeacherPhoto({
    required String teacherId,
    required Uint8List bytes,
  }) async {
    try {
      final ref = _storage.ref().child('teacher_profiles/$teacherId.jpg');
      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'teacherId': teacherId,
          'uploadedAt': DateTime.now().toUtc().toIso8601String(),
        },
      );

      final uploadTask = ref.putData(bytes, metadata);
      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('TeacherStorageService.uploadTeacherPhoto error: $e');
      }
      rethrow;
    }
  }

  /// Deletes the teacher's profile photo from Firebase Storage.
  /// Safely ignores `object-not-found` error if the file was already deleted or missing.
  Future<void> deleteTeacherPhoto({
    required String teacherId,
    String? photoUrl,
  }) async {
    // 1. Try deleting via storage path
    try {
      final ref = _storage.ref().child('teacher_profiles/$teacherId.jpg');
      await ref.delete();
      return;
    } on FirebaseException catch (e) {
      if (kDebugMode) {
        if (e.code == 'object-not-found') {
          debugPrint('Teacher photo object not found on storage, continuing: ${e.message}');
        } else {
          debugPrint('FirebaseStorage error deleting teacher photo: $e');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Unexpected error deleting teacher photo: $e');
      }
    }

    // 2. Fallback: if photoUrl is a valid storage download URL, attempt delete via refFromURL
    if (photoUrl != null &&
        photoUrl.isNotEmpty &&
        (photoUrl.contains('firebasestorage.googleapis.com') || photoUrl.startsWith('gs://'))) {
      try {
        final urlRef = _storage.refFromURL(photoUrl);
        await urlRef.delete();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Failed to delete by refFromURL: $e');
        }
      }
    }
  }

  /// Generates a new unique Firestore document ID for a teacher
  String newTeacherId() {
    return FirebaseFirestore.instance.collection('teachers').doc().id;
  }
}
