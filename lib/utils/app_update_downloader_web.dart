import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_update_downloader_stub.dart';

Future<ApkDownloadResult> downloadAndInstallUpdate({
  required String downloadUrl,
  required DownloadProgressCallback onProgress,
  CancelToken? cancelToken,
}) async {
  final uri = Uri.parse(downloadUrl.trim());
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched) {
    throw Exception('Unable to open update URL in browser.');
  }
  return const ApkDownloadResult(
    openedInBrowser: true,
    message: 'Opening update download in browser...',
  );
}

Future<bool> launchStoredApkInstaller(String filePath) async {
  return false;
}
