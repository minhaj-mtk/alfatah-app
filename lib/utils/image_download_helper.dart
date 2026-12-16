import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'image_download_helper_stub.dart'
    if (dart.library.html) 'image_download_helper_web.dart'
    if (dart.library.io) 'image_download_helper_io.dart' as platform;

class ImageDownloadHelper {
  /// Fetches image bytes via `http.get` and saves/downloads the photo
  /// on Mobile, Desktop, or Flutter Web. Returns a user-facing status message.
  static Future<String> downloadImage(String imageUrl) async {
    final cleanUrl = imageUrl.trim();
    if (cleanUrl.isEmpty) {
      throw Exception('Invalid image URL.');
    }

    final fileName = 'alfatah_event_${DateTime.now().millisecondsSinceEpoch}.jpg';

    try {
      final response = await http
          .get(Uri.parse(cleanUrl))
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        return await platform.saveImageBytes(
          bytes: Uint8List.fromList(response.bodyBytes),
          fileName: fileName,
          fallbackUrl: cleanUrl,
        );
      }
      throw Exception('HTTP ${response.statusCode}');
    } catch (_) {
      // Fallback for Web CORS or restricted storage: use Cloudinary fl_attachment
      final attachmentUrl = _withCloudinaryAttachment(cleanUrl);
      final uri = Uri.parse(attachmentUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return 'Downloading photo...';
      }
      rethrow;
    }
  }

  static String _withCloudinaryAttachment(String url) {
    if (url.contains('res.cloudinary.com') &&
        url.contains('/upload/') &&
        !url.contains('fl_attachment')) {
      return url.replaceFirst('/upload/', '/upload/fl_attachment/');
    }
    return url;
  }
}
