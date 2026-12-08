import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../constants/app_constants.dart';

@immutable
class ReleaseInfo {
  const ReleaseInfo({
    required this.version,
    required this.buildNumber,
    required this.notes,
    required this.apkUrl,
    required this.apkName,
    this.sha256,
  });

  final String version;
  final int? buildNumber;
  final String notes;
  final String apkUrl;
  final String apkName;
  final String? sha256;

  String get label =>
      buildNumber == null ? 'v$version' : 'v$version ($buildNumber)';

  /// 解析 GitHub Releases `latest` 接口返回的 JSON。tag 形如 `v1.2.1+20261210`。
  /// 没有可用 APK 或 tag 无法识别时返回 null。
  static ReleaseInfo? fromGithubJson(Map<String, dynamic> json) {
    final tag = json['tag_name'];
    if (tag is! String) return null;
    final match = RegExp(r'^v?(\d+(?:\.\d+)*)(?:\+(\d+))?$').firstMatch(tag);
    if (match == null) return null;

    final assets = (json['assets'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((asset) =>
            (asset['name'] as String? ?? '').toLowerCase().endsWith('.apk') &&
            asset['browser_download_url'] is String)
        .toList();
    if (assets.isEmpty) return null;
    final asset = assets.firstWhere(
      (item) => (item['name'] as String).toLowerCase().contains('arm64'),
      orElse: () => assets.first,
    );

    final digest = asset['digest'];
    return ReleaseInfo(
      version: match.group(1)!,
      buildNumber: int.tryParse(match.group(2) ?? ''),
      notes: (json['body'] as String?)?.trim() ?? '',
      apkUrl: asset['browser_download_url'] as String,
      apkName: asset['name'] as String,
      sha256: digest is String && digest.startsWith('sha256:')
          ? digest.substring(7).toLowerCase()
          : null,
    );
  }
}

int compareVersions(String a, String b) {
  final left = a.split('.').map((part) => int.tryParse(part) ?? 0).toList();
  final right = b.split('.').map((part) => int.tryParse(part) ?? 0).toList();
  final length = left.length > right.length ? left.length : right.length;
  for (var i = 0; i < length; i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l.compareTo(r);
  }
  return 0;
}

bool isNewerRelease(
  ReleaseInfo release, {
  String? currentVersion,
  int? currentBuild,
}) {
  final byVersion = compareVersions(
      release.version, currentVersion ?? AppConstants.appVersion);
  if (byVersion != 0) return byVersion > 0;
  return (release.buildNumber ?? 0) >
      (currentBuild ?? AppConstants.appBuildNumberValue);
}

class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AppUpdateService {
  AppUpdateService({
    HttpClient Function()? clientFactory,
    MethodChannel? channel,
    this.latestReleaseUrl = defaultLatestReleaseUrl,
  })  : _clientFactory = clientFactory ?? HttpClient.new,
        _channel = channel ?? const MethodChannel('timer_app/update');

  static const defaultLatestReleaseUrl =
      'https://api.github.com/repos/ziben/timer_app/releases/latest';

  final HttpClient Function() _clientFactory;
  final MethodChannel _channel;
  final String latestReleaseUrl;

  /// 返回比当前版本新的发布；已是最新时返回 null。
  Future<ReleaseInfo?> checkForUpdate() async {
    final client = _clientFactory()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(Uri.parse(latestReleaseUrl));
      request.headers.set('Accept', 'application/vnd.github+json');
      final response = await request.close().timeout(
            const Duration(seconds: 15),
          );
      if (response.statusCode == HttpStatus.notFound) return null;
      if (response.statusCode != HttpStatus.ok) {
        throw UpdateException('检查失败（HTTP ${response.statusCode}）');
      }
      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final release = ReleaseInfo.fromGithubJson(decoded);
      if (release == null || !isNewerRelease(release)) return null;
      return release;
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw const UpdateException('网络超时，请稍后重试');
    } on SocketException {
      throw const UpdateException('无法连接网络');
    } on FormatException {
      throw const UpdateException('更新信息格式错误');
    } finally {
      client.close(force: true);
    }
  }

  /// 下载 APK 到应用缓存并校验 SHA-256，返回文件路径。
  Future<String> download(
    ReleaseInfo release, {
    void Function(double progress)? onProgress,
  }) async {
    final dir = await _channel.invokeMethod<String>('getUpdateDir');
    if (dir == null) throw const UpdateException('无法获取下载目录');
    final target = File('$dir${Platform.pathSeparator}update.apk');
    if (await target.exists()) await target.delete();

    final client = _clientFactory()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(Uri.parse(release.apkUrl));
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw UpdateException('下载失败（HTTP ${response.statusCode}）');
      }
      final total = response.contentLength;
      var received = 0;
      final sink = target.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress?.call(received / total);
        }
      } finally {
        await sink.close();
      }

      final expected = release.sha256;
      if (expected != null) {
        final actual = (await sha256.bind(target.openRead()).first).toString();
        if (actual != expected) {
          await target.delete();
          throw const UpdateException('安装包校验失败，请重试');
        }
      }
      return target.path;
    } on SocketException {
      throw const UpdateException('下载中断，请检查网络');
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> canInstallPackages() async =>
      await _channel.invokeMethod<bool>('canInstallPackages') ?? false;

  Future<void> openInstallSettings() =>
      _channel.invokeMethod<void>('openInstallSettings');

  Future<void> installApk(String path) =>
      _channel.invokeMethod<void>('installApk', {'path': path});
}
