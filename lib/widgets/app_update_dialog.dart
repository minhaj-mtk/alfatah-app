import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/app_update_service.dart';
import '../utils/app_update_downloader.dart';

class AppUpdateDialog extends StatefulWidget {
  final AppUpdateInfo updateInfo;

  const AppUpdateDialog({
    super.key,
    required this.updateInfo,
  });

  static Future<void> show(BuildContext context, AppUpdateInfo info) {
    return showDialog<void>(
      context: context,
      barrierDismissible: !info.forceUpdate,
      builder: (_) => AppUpdateDialog(updateInfo: info),
    );
  }

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  bool _isDownloading = false;
  bool _downloadFinished = false;
  double? _progress; // null -> indeterminate until totalBytes known
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedFilePath;
  String? _statusMessage;
  CancelToken? _cancelToken;

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _onUpdateNowPressed() async {
    if (_isDownloading) return;

    if (!_isAndroid) {
      await _startDownloadOrBrowser();
      return;
    }

    setState(() {
      _isDownloading = true;
      _downloadFinished = false;
      _progress = null;
      _receivedBytes = 0;
      _totalBytes = 0;
      _statusMessage = 'Preparing download...';
      _cancelToken = CancelToken();
    });

    await _startDownloadOrBrowser();
  }

  Future<void> _startDownloadOrBrowser() async {
    try {
      final result = await AppUpdateDownloader.downloadAndInstall(
        downloadUrl: widget.updateInfo.downloadUrl,
        cancelToken: _cancelToken,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
            if (total > 0) {
              _progress = (received / total).clamp(0.0, 1.0);
              final pct = (_progress! * 100).round();
              _statusMessage = 'Downloading update... $pct%';
            } else {
              _progress = null;
              _statusMessage = 'Downloading update... ${_formatBytes(received)}';
            }
          });
        },
      );

      if (!mounted) return;

      if (result.openedInBrowser) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message,
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            backgroundColor: _forestGreen,
            behavior: SnackBarBehavior.floating,
          ),
        );
        if (!widget.updateInfo.forceUpdate) {
          Navigator.of(context).pop();
        } else {
          setState(() {
            _isDownloading = false;
            _statusMessage = result.message;
          });
        }
        return;
      }

      setState(() {
        _isDownloading = false;
        _downloadFinished = true;
        _progress = 1.0;
        _downloadedFilePath = result.filePath;
        _statusMessage = result.openedInstaller
            ? 'Installer launched. Follow the prompt to update.'
            : result.message;
      });
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) return;
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _statusMessage = 'Update download interrupted. Please try again.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _statusMessage = 'Unable to download update: $e';
      });
    }
  }

  Future<void> _retryLaunchInstaller() async {
    final path = _downloadedFilePath;
    if (path == null) return;
    final opened = await AppUpdateDownloader.launchStoredApk(path);
    if (!mounted) return;
    if (!opened) {
      // Fallback to external browser if PackageInstaller could not open local file
      await AppUpdateDownloader.downloadAndInstall(
        downloadUrl: widget.updateInfo.downloadUrl,
        onProgress: (_, __) {},
      );
    }
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final canDismiss = !widget.updateInfo.forceUpdate && !_isDownloading;

    return PopScope(
      canPop: canDismiss,
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
            maxWidth: 420,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // ─── HEADER ICON + TITLE ──────────────────────────────────────
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _mintBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.system_update_rounded,
                      color: _forestGreen,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isDownloading
                              ? 'Downloading Update'
                              : (_downloadFinished ? 'Ready to Install' : 'Update Available'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: _mintBg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'v${widget.updateInfo.currentVersion} → v${widget.updateInfo.latestVersion}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _forestGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // ─── BODY: DOWNLOAD PROGRESS OR RELEASE NOTES ─────────────────
              if (_isDownloading || _downloadFinished) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAF7),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: _downloadFinished
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: _forestGreen,
                                    size: 22,
                                  )
                                : CircularProgressIndicator(
                                    value: _progress,
                                    strokeWidth: 2.5,
                                    color: _forestGreen,
                                    backgroundColor: const Color(0xFFE2E8F0),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _statusMessage ?? 'Downloading update...',
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: _downloadFinished ? 1.0 : _progress,
                          minHeight: 8,
                          color: _forestGreen,
                          backgroundColor: const Color(0xFFE2E8F0),
                        ),
                      ),
                      if (_totalBytes > 0) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${_formatBytes(_receivedBytes)} / ${_formatBytes(_totalBytes)}',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ] else ...[
                Text(
                  widget.updateInfo.releaseNotes.isNotEmpty
                      ? widget.updateInfo.releaseNotes
                      : 'A new version of Al Fatah is available with performance improvements and new features.',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    height: 1.55,
                    color: const Color(0xFF475569),
                  ),
                ),
                if (_statusMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _statusMessage!,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade700,
                    ),
                  ),
                ],
              ],

              const SizedBox(height: 22),

              // ─── FOOTER ACTION BUTTONS ────────────────────────────────────
              if (_isDownloading)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!widget.updateInfo.forceUpdate)
                      TextButton(
                        onPressed: () {
                          _cancelToken?.cancel();
                          Navigator.of(context).pop();
                        },
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ),
                  ],
                )
              else if (_downloadFinished)
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!widget.updateInfo.forceUpdate)
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(
                            'Close',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ElevatedButton.icon(
                        onPressed: _retryLaunchInstaller,
                        icon: const Icon(Icons.install_mobile_rounded, size: 17),
                        label: Text(
                          'Install Update',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forestGreen,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!widget.updateInfo.forceUpdate)
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(
                            'Later',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ElevatedButton.icon(
                        onPressed: _onUpdateNowPressed,
                        icon: const Icon(Icons.download_rounded, size: 17),
                        label: Text(
                          'Update Now',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forestGreen,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
