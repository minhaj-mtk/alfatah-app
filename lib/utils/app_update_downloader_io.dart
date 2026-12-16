import 'dart:io';
import 'package:dio/dio.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_update_downloader_stub.dart';

Future<ApkDownloadResult> downloadAndInstallUpdate({
  required String downloadUrl,
  required DownloadProgressCallback onProgress,
  CancelToken? cancelToken,
}) async {
  final trimmedUrl = downloadUrl.trim();
  if (trimmedUrl.isEmpty) {
    throw Exception('Download URL is empty.');
  }

  // Non-Android IO platforms (iOS, Windows, macOS, Linux) open external browser
  if (!Platform.isAndroid) {
    final uri = Uri.parse(trimmedUrl);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw Exception('Unable to open update URL in browser.');
    }
    return const ApkDownloadResult(
      openedInBrowser: true,
      message: 'Opening update download in browser...',
    );
  }

  // Request install-unknown-apps permission when needed on Android
  try {
    final installStatus = await Permission.requestInstallPackages.status;
    if (!installStatus.isGranted) {
      await Permission.requestInstallPackages.request();
    }
  } catch (_) {}

  final directUrl = _normalizeDirectDownloadUrl(trimmedUrl);
  final tempDir = await getTemporaryDirectory();
  final filePath = '${tempDir.path}${Platform.pathSeparator}al_fatah_update.apk';

  try {
    final existingFile = File(filePath);
    if (await existingFile.exists()) {
      await existingFile.delete();
    }

    final dio = Dio(
      BaseOptions(
        followRedirects: true,
        maxRedirects: 8,
        connectTimeout: const Duration(seconds: 25),
        receiveTimeout: const Duration(minutes: 5),
      ),
    );

    final response = await dio.download(
      directUrl,
      filePath,
      cancelToken: cancelToken,
      onReceiveProgress: onProgress,
    );

    final contentType =
        (response.headers.value('content-type') ?? '').toLowerCase();
    final downloadedFile = File(filePath);
    final fileExists = await downloadedFile.exists();
    final fileSize = fileExists ? await downloadedFile.length() : 0;

    // Verify it is an actual APK (ZIP magic bytes 'PK') rather than an HTML
    // virus-scan warning page from Google Drive or a web error page.
    final isHtml = contentType.contains('text/html');
    final isZipApk = fileExists &&
        fileSize > 50 * 1024 &&
        await _hasApkZipHeader(downloadedFile);

    if (isHtml || !isZipApk) {
      if (fileExists) {
        try {
          await downloadedFile.delete();
        } catch (_) {}
      }
      throw const _BrowserFallbackRequired(
        'Direct download returned a web confirmation page.',
      );
    }

    final opened = await launchStoredApkInstaller(filePath);
    if (opened) {
      return ApkDownloadResult(
        openedInstaller: true,
        filePath: filePath,
        message: 'APK downloaded. Launching Android installer...',
      );
    }

    return ApkDownloadResult(
      openedInstaller: false,
      filePath: filePath,
      message: 'Download complete. Tap "Install Update" to launch installer.',
    );
  } on DioException catch (e) {
    if (e.type == DioExceptionType.cancel) {
      rethrow;
    }
    return _fallbackToExternalBrowser(trimmedUrl);
  } on _BrowserFallbackRequired {
    return _fallbackToExternalBrowser(trimmedUrl);
  } catch (_) {
    return _fallbackToExternalBrowser(trimmedUrl);
  }
}

Future<bool> launchStoredApkInstaller(String filePath) async {
  try {
    final result = await OpenFilex.open(
      filePath,
      type: 'application/vnd.android.package-archive',
    );
    return result.type == ResultType.done;
  } catch (_) {
    return false;
  }
}

Future<ApkDownloadResult> _fallbackToExternalBrowser(String url) async {
  final uri = Uri.parse(url);
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched) {
    throw Exception('Download failed and could not open external browser.');
  }
  return const ApkDownloadResult(
    openedInBrowser: true,
    message: 'Opening download in browser...',
  );
}

Future<bool> _hasApkZipHeader(File file) async {
  RandomAccessFile? raf;
  try {
    raf = await file.open();
    final bytes = await raf.read(2);
    return bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
  } catch (_) {
    return false;
  } finally {
    await raf?.close();
  }
}

String _normalizeDirectDownloadUrl(String url) {
  // Convert Google Drive share links into direct download links when possible
  final driveFileMatch = RegExp(
    r'https?://drive\.google\.com/file/d/([a-zA-Z0-9_-]+)',
  ).firstMatch(url);
  if (driveFileMatch != null) {
    final id = driveFileMatch.group(1);
    return 'https://drive.google.com/uc?export=download&confirm=t&id=$id';
  }
  return url;
}

class _BrowserFallbackRequired implements Exception {
  final String message;
  const _BrowserFallbackRequired(this.message);
}
