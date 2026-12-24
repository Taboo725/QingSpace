import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:qing_space/core/app_info.dart';
import 'package:qing_space/core/repo/repo_host.dart';
import 'package:qing_space/features/update/release.dart';
import 'package:qing_space/features/update/semantic_version.dart';
import 'package:qing_space/features/update/update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

SemanticVersion v(String text) => SemanticVersion.tryParse(text)!;

Map<String, dynamic> releaseJson(
  String tag, {
  List<Map<String, dynamic>> assets = const [],
}) => {'tag_name': tag, 'body': 'notes', 'assets': assets};

Map<String, dynamic> assetJson(String name) => {
  'name': name,
  'browser_download_url': 'https://example.com/$name',
  'size': 1024,
};

ReleaseAsset asset(String name) =>
    (name: name, url: 'https://example.com/$name', size: 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    PackageInfo.setMockInitialValues(
      appName: 'QingSpace',
      packageName: 'com.qingspace.app',
      version: '1.1.0',
      buildNumber: '5',
      buildSignature: '',
    );
    await AppInfo.load();
  });

  group('SemanticVersion', () {
    test('reads tags with or without a v, and missing parts as zero', () {
      expect('${v(' v1.2.3 ')}', '1.2.3');
      expect(v('2'), const SemanticVersion(2, 0, 0));
      expect(v('1.2.3-beta.1').preRelease, 'beta.1');
      for (final text in ['latest', '', 'v']) {
        expect(SemanticVersion.tryParse(text), isNull);
      }
    });

    test('compares as numbers', () {
      expect(v('1.10.0') > v('1.9.0'), isTrue);
      expect(v('2.0.0') > v('1.99.99'), isTrue);
      expect(v('1.0.10') > v('1.0.9'), isTrue);
      expect(v('1.2.3') > v('1.2.3'), isFalse);
      expect(v('1.2.3') > v('1.2.4'), isFalse);
    });

    test('puts a pre-release before the release', () {
      expect(v('1.0.0') > v('1.0.0-beta'), isTrue);
      expect(v('1.0.0-beta') > v('1.0.0'), isFalse);
    });
  });

  group('Release', () {
    test('lists its Android packages and nothing else', () {
      final release = Release.fromJson(
        releaseJson(
          'v9.9.9',
          assets: [
            assetJson('QingSpace-9.9.9-windows-x64.zip'),
            assetJson('QingSpace-9.9.9-android-arm64-v8a.apk'),
            {'name': 'no-address.apk'},
          ],
        ),
      )!;
      expect(release.version, v('9.9.9'));
      expect(release.notes, 'notes');
      expect(release.pageUrl, AppInfo.releasesUrl);
      expect(release.apks.single.name, 'QingSpace-9.9.9-android-arm64-v8a.apk');
      expect(release.apks.single.size, 1024);
    });

    test('needs a tag that is a version', () {
      expect(Release.fromJson(releaseJson('nightly')), isNull);
    });
  });

  group('the package to install', () {
    final apks = [
      asset('QingSpace-1.1.0-android-arm64-v8a.apk'),
      asset('QingSpace-1.1.0-android-armeabi-v7a.apk'),
      asset('QingSpace-1.1.0-android-x86_64.apk'),
    ];

    test('is the one for the device', () {
      for (final abi in ['arm64-v8a', 'armeabi-v7a', 'x86_64']) {
        expect(selectApk(apks, abi)!.name, contains(abi));
      }
    });

    test('is never one for a different architecture', () {
      expect(selectApk(apks.sublist(0, 1), 'armeabi-v7a'), isNull);
      expect(selectApk(apks, 'riscv64'), isNull);
      expect(selectApk(apks, null), isNull);
      expect(selectApk(const [], 'arm64-v8a'), isNull);
    });

    test('may be a universal one', () {
      final universal = [asset('QingSpace-1.1.0-android.apk')];
      for (final abi in ['arm64-v8a', 'riscv64', null]) {
        expect(selectApk(universal, abi), universal.single);
      }
    });
  });

  group('UpdateService', () {
    late List<http.Request> requests;

    Future<UpdateService> service(
      Object body, {
      int status = 200,
      Map<String, Object> settings = const {},
    }) async {
      requests = [];
      SharedPreferences.setMockInitialValues(settings);
      return UpdateService(
        await SharedPreferences.getInstance(),
        client: MockClient((request) async {
          requests.add(request);
          return http.Response(
            body is String ? body : jsonEncode(body),
            status,
          );
        }),
      );
    }

    test('finds a newer release', () async {
      final updates = await service(releaseJson('v9.9.9'));
      expect((await updates.check())!.version, v('9.9.9'));
    });

    test('has nothing to offer if there is none', () async {
      for (final tag in ['v1.0.3', 'v1.1.0', 'nightly']) {
        expect(await (await service(releaseJson(tag))).check(), isNull);
      }
      expect(await (await service('{}', status: 404)).check(), isNull);
    });

    test('fails when asked by the user, not when it asked itself', () async {
      for (final updates in [
        await service('{}', status: 403),
        await service('not json'),
      ]) {
        expect(await updates.checkInBackground(), isNull);
        await expectLater(updates.check(), throwsException);
      }
      await expectLater(
        (await service('{}', status: 403)).check(),
        throwsA(isA<RepoException>()),
      );
    });

    test('never sends the user’s token', () async {
      await (await service(
        releaseJson('v9.9.9'),
        settings: {'github_token': 'secret'},
      )).check();
      expect(requests.single.headers.keys, isNot(contains('authorization')));
      expect('${requests.single.url}', isNot(contains('secret')));
    });

    test('checks by itself at most once a day', () async {
      final updates = await service(releaseJson('v9.9.9'));
      expect(await updates.checkInBackground(), isNotNull);
      expect(await updates.checkInBackground(), isNull);
      expect(requests, hasLength(1));
    });

    test('does not check by itself when told not to', () async {
      final updates = await service(releaseJson('v9.9.9'));
      expect(updates.checksAutomatically, isTrue);
      await updates.setChecksAutomatically(false);
      expect(await updates.checkInBackground(), isNull);
      expect(requests, isEmpty);
    });

    test('mentions a skipped release only when asked', () async {
      final updates = await service(
        releaseJson('v9.9.9'),
        settings: {'update_skipped_version': '9.9.9'},
      );
      expect(await updates.checkInBackground(), isNull);
      expect(await updates.check(), isNotNull);
    });
  });
}
