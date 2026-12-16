import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../widgets/app_update_dialog.dart';

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final String downloadUrl;
  final String releaseNotes;
  final bool forceUpdate;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.downloadUrl,
    this.releaseNotes = '',
    this.forceUpdate = false,
  });
}

class AppUpdateService {
  static const String _fallbackVersion = '1.0.5';

  static bool _hasCheckedUpdate = false;
  static bool _isChecking = false;
  static bool _isDialogShowing = false;

  /// Waits 800ms after first frame so transitions settle, then checks Firestore
  /// (`app_config/version_info` -> fallback `app_config/update` / `settings/app_update`)
  /// once per app launch and presents the Update Dialog if a newer version exists.
  static Future<void> checkForUpdateIfNeeded(
    BuildContext context, {
    bool forceCheck = false,
  }) async {
    if (!forceCheck && (_hasCheckedUpdate || _isChecking)) return;
    if (_isDialogShowing) return;

    _isChecking = true;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (!context.mounted) return;
      if (!forceCheck && _hasCheckedUpdate) return;

      _hasCheckedUpdate = true;

      final info = await fetchAvailableUpdate();
      if (info == null || !context.mounted) return;

      _isDialogShowing = true;
      try {
        await AppUpdateDialog.show(context, info);
      } finally {
        _isDialogShowing = false;
      }
    } finally {
      _isChecking = false;
    }
  }

  static Future<String> _readCurrentVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final v = packageInfo.version.trim();
      if (v.isNotEmpty) return v;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('PackageInfo fallback note: $e');
      }
    }
    return _fallbackVersion;
  }

  static Future<AppUpdateInfo?> fetchAvailableUpdate() async {
    try {
      final currentVersion = await _readCurrentVersion();
      final firestore = FirebaseFirestore.instance;
      Map<String, dynamic>? data;

      // 1. Primary document: app_config/version_info
      try {
        final doc = await firestore
            .collection('app_config')
            .doc('version_info')
            .get();
        if (doc.exists && doc.data() != null) {
          data = doc.data();
        }
      } catch (_) {}

      // 2. Fallback: app_config/update
      if (data == null) {
        try {
          final doc = await firestore.collection('app_config').doc('update').get();
          if (doc.exists && doc.data() != null) {
            data = doc.data();
          }
        } catch (_) {}
      }

      // 3. Fallback: settings/app_update
      if (data == null) {
        try {
          final doc = await firestore.collection('settings').doc('app_update').get();
          if (doc.exists && doc.data() != null) {
            data = doc.data();
          }
        } catch (_) {}
      }

      // 4. Fallback: settings/institution_info (if update fields live there)
      if (data == null) {
        try {
          final doc = await firestore.collection('settings').doc('institution_info').get();
          final d = doc.data();
          if (d != null &&
              (d['latest_version'] != null ||
                  d['latestVersion'] != null ||
                  d['download_url'] != null ||
                  d['downloadUrl'] != null)) {
            data = d;
          }
        } catch (_) {}
      }

      if (data == null) return null;

      final latestVersion = (data['latest_version'] ??
              data['latestVersion'] ??
              data['version'] ??
              '')
          .toString()
          .trim();
      final downloadUrl = (data['download_url'] ??
              data['downloadUrl'] ??
              data['apk_url'] ??
              data['apkUrl'] ??
              '')
          .toString()
          .trim();
      final releaseNotes = (data['release_notes'] ??
              data['releaseNotes'] ??
              data['changelog'] ??
              '')
          .toString()
          .trim();
      final forceUpdate =
          data['force_update'] == true || data['forceUpdate'] == true;

      if (kDebugMode) {
        debugPrint('Current version: $currentVersion, Latest: $latestVersion');
      }

      if (latestVersion.isEmpty || downloadUrl.isEmpty) {
        return null;
      }

      if (!_isNewerVersion(latestVersion, currentVersion)) {
        return null;
      }

      return AppUpdateInfo(
        currentVersion: currentVersion,
        latestVersion: latestVersion,
        downloadUrl: downloadUrl,
        releaseNotes: releaseNotes,
        forceUpdate: forceUpdate,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AppUpdateService.fetchAvailableUpdate note: $e');
      }
      return null;
    }
  }

  static bool _isNewerVersion(String latest, String current) {
    final latestParts = _parseVersionParts(latest);
    final currentParts = _parseVersionParts(current);

    final maxLen = latestParts.length > currentParts.length
        ? latestParts.length
        : currentParts.length;

    for (int i = 0; i < maxLen; i++) {
      final l = i < latestParts.length ? latestParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }
    return false;
  }

  static List<int> _parseVersionParts(String version) {
    final cleaned = version.split('+').first.trim().replaceAll(RegExp(r'^v'), '');
    return cleaned
        .split('.')
        .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }
}
