import 'dart:io';
import 'dart:typed_data';
import 'package:url_launcher/url_launcher.dart';

Future<String> saveImageBytes({
  required Uint8List bytes,
  required String fileName,
  required String fallbackUrl,
}) async {
  // Try saving to Android Pictures / Download directory if accessible
  final List<String> candidateDirs = [];
  if (Platform.isAndroid) {
    candidateDirs.add('/storage/emulated/0/Pictures/AlFatahDars');
    candidateDirs.add('/storage/emulated/0/Download');
  } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      candidateDirs.add('$home${Platform.pathSeparator}Downloads');
    }
  }

  for (final dirPath in candidateDirs) {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(bytes, flush: true);
      return 'Photo saved to gallery!';
    } catch (_) {
      // Try next directory or fallback to external download URL
    }
  }

  // Fallback: trigger external download via Cloudinary fl_attachment or direct URL
  final downloadUri = Uri.parse(_withCloudinaryAttachment(fallbackUrl));
  if (await canLaunchUrl(downloadUri)) {
    await launchUrl(downloadUri, mode: LaunchMode.externalApplication);
    return 'Downloading photo...';
  }

  throw Exception('Unable to save photo on this device.');
}

String _withCloudinaryAttachment(String url) {
  if (url.contains('res.cloudinary.com') &&
      url.contains('/upload/') &&
      !url.contains('fl_attachment')) {
    return url.replaceFirst('/upload/', '/upload/fl_attachment/');
  }
  return url;
}
