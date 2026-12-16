import 'package:dio/dio.dart';
import 'app_update_downloader_stub.dart'
    show ApkDownloadResult, DownloadProgressCallback;
import 'app_update_downloader_stub.dart'
    if (dart.library.html) 'app_update_downloader_web.dart'
    if (dart.library.io) 'app_update_downloader_io.dart' as platform;

export 'app_update_downloader_stub.dart'
    show ApkDownloadResult, DownloadProgressCallback;

class AppUpdateDownloader {
  static Future<ApkDownloadResult> downloadAndInstall({
    required String downloadUrl,
    required DownloadProgressCallback onProgress,
    CancelToken? cancelToken,
  }) {
    return platform.downloadAndInstallUpdate(
      downloadUrl: downloadUrl,
      onProgress: onProgress,
      cancelToken: cancelToken,
    );
  }

  static Future<bool> launchStoredApk(String filePath) {
    return platform.launchStoredApkInstaller(filePath);
  }
}
