import 'package:flutter_test/flutter_test.dart';
import 'package:timer_app/services/app_update_service.dart';

Map<String, dynamic> _release(String tag, List<Map<String, dynamic>> assets) =>
    {'tag_name': tag, 'body': ' 说明 ', 'assets': assets};

Map<String, dynamic> _asset(String name, {String? digest}) => {
      'name': name,
      'browser_download_url': 'https://example.com/$name',
      if (digest != null) 'digest': digest,
    };

void main() {
  group('ReleaseInfo.fromGithubJson', () {
    test('解析 tag、说明与 sha256，并优先选择 arm64 APK', () {
      final info = ReleaseInfo.fromGithubJson(_release('v1.2.1+20261210', [
        _asset('app-armeabi.apk'),
        _asset('app-arm64-release.apk', digest: 'sha256:ABC123'),
      ]))!;
      expect(info.version, '1.2.1');
      expect(info.buildNumber, 20261210);
      expect(info.notes, '说明');
      expect(info.apkName, 'app-arm64-release.apk');
      expect(info.sha256, 'abc123');
    });

    test('无 APK 或 tag 非法时返回 null', () {
      expect(ReleaseInfo.fromGithubJson(_release('v1.2.1', [])), isNull);
      expect(
        ReleaseInfo.fromGithubJson(_release('nightly', [_asset('a.apk')])),
        isNull,
      );
    });
  });

  group('isNewerRelease', () {
    ReleaseInfo make(String version, int? build) => ReleaseInfo(
          version: version,
          buildNumber: build,
          notes: '',
          apkUrl: 'u',
          apkName: 'a.apk',
        );

    test('先比版本号再比 build', () {
      expect(
          isNewerRelease(make('1.10.0', 1),
              currentVersion: '1.9.0', currentBuild: 99),
          isTrue);
      expect(
          isNewerRelease(make('1.2.0', 101),
              currentVersion: '1.2.0', currentBuild: 100),
          isTrue);
      expect(
          isNewerRelease(make('1.2.0', 100),
              currentVersion: '1.2.0', currentBuild: 100),
          isFalse);
      expect(
          isNewerRelease(make('1.1.9', 999),
              currentVersion: '1.2.0', currentBuild: 1),
          isFalse);
    });
  });
}
