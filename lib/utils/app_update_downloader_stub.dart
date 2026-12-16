import 'package:dio/dio.dart';

typedef DownloadProgressCallback = void Function(int receivedBytes, int totalBytes);

class ApkDownloadResult {
  final bool openedInstaller;
  final bool openedInBrowser;
  final String? filePath;
  final String message;

  const ApkDownloadResult({
    this.openedInstaller = false,
    this.openedInBrowser = false,
    this.filePath,
    required this.message,
  });
}

Future<ApkDownloadResult> downloadAndInstallUpdate({
  required String downloadUrl,
  required DownloadProgressCallback onProgress,
  CancelToken? cancelToken,
}) async {
  throw UnsupportedError('Platform not supported for app updates.');
}

Future<bool> launchStoredApkInstaller(String filePath) async {
  return false;
}
