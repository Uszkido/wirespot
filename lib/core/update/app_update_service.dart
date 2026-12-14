import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../branding/app_branding.dart';

class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.releaseUrl,
    required this.apkUrl,
  });

  final String version;
  final String releaseUrl;
  final String? apkUrl;
}

class AppUpdateService {
  const AppUpdateService();

  static const _latestReleaseUrl =
      'https://api.github.com/repos/Uszkido/wirespot/releases/latest';

  Future<AppUpdate?> check() async {
    final response = await Dio(
      BaseOptions(
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'WireSpot/${AppBranding.version}',
        },
        receiveTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 8),
      ),
    ).get<dynamic>(_latestReleaseUrl);

    final data = response.data;
    if (data is! Map) return null;
    final tag = data['tag_name']?.toString() ?? '';
    final latestVersion = _normaliseVersion(tag);
    if (latestVersion == null ||
        !_isNewer(latestVersion, AppBranding.version)) {
      return null;
    }

    final releaseUrl = data['html_url']?.toString();
    if (releaseUrl == null || releaseUrl.isEmpty) return null;
    final assets = data['assets'];
    String? apkUrl;
    if (assets is List) {
      for (final asset in assets) {
        if (asset is! Map) continue;
        final name = asset['name']?.toString().toLowerCase() ?? '';
        final url = asset['browser_download_url']?.toString();
        if (name.endsWith('.apk') && url != null && url.isNotEmpty) {
          apkUrl = url;
          break;
        }
      }
    }

    return AppUpdate(
      version: latestVersion,
      releaseUrl: releaseUrl,
      apkUrl: apkUrl,
    );
  }

  Future<bool> downloadAndInstall(AppUpdate update) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        update.apkUrl == null) {
      return false;
    }
    final directory = await getTemporaryDirectory();
    final apk = '${directory.path}/wirespot-${update.version}.apk';
    await Dio().download(update.apkUrl!, apk);
    await const MethodChannel(
      'com.wirespot.app/update',
    ).invokeMethod<void>('installApk', {'path': apk});
    return true;
  }

  String? _normaliseVersion(String value) {
    final match = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)').firstMatch(value.trim());
    if (match == null) return null;
    return '${match.group(1)}.${match.group(2)}.${match.group(3)}';
  }

  bool _isNewer(String latest, String current) {
    final latestParts = latest.split('.').map(int.parse).toList();
    final currentVersion = _normaliseVersion(current) ?? '0.0.0';
    final currentParts = currentVersion.split('.').map(int.parse).toList();
    for (var index = 0; index < 3; index++) {
      if (latestParts[index] != currentParts[index]) {
        return latestParts[index] > currentParts[index];
      }
    }
    return false;
  }
}
