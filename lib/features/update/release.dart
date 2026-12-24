import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/app_info.dart';
import 'semantic_version.dart';

/// A file attached to a release.
typedef ReleaseAsset = ({String name, String url, int size});

/// A published version of the app.
@immutable
class Release {
  const Release({
    required this.version,
    this.notes = '',
    this.pageUrl = AppInfo.releasesUrl,
    this.apks = const [],
  });

  /// Reads a release from GitHub's API; null if its tag is not a version.
  static Release? fromJson(Map<String, dynamic> json) {
    final version = SemanticVersion.tryParse('${json['tag_name']}');
    if (version == null) return null;
    return Release(
      version: version,
      notes: '${json['body'] ?? ''}'.trim(),
      pageUrl: json['html_url'] as String? ?? AppInfo.releasesUrl,
      apks: [
        for (final asset in (json['assets'] as List? ?? []).cast<Map>())
          if (asset case {
            'name': final String name,
            'browser_download_url': final String url,
          } when name.toLowerCase().endsWith('.apk'))
            (name: name, url: url, size: asset['size'] as int? ?? 0),
      ],
    );
  }

  final SemanticVersion version;

  /// What is new, in Markdown.
  final String notes;

  /// Where to download it by hand.
  final String pageUrl;

  /// The Android packages, one for each processor architecture.
  final List<ReleaseAsset> apks;

  /// The package for this device, if the app can install the update itself.
  ReleaseAsset? get installable =>
      Platform.isAndroid ? selectApk(apks, _androidAbi) : null;
}

/// Android's name for the architecture this process was compiled for.
final _androidAbi = switch (Abi.current()) {
  Abi.androidArm64 => 'arm64-v8a',
  Abi.androidArm => 'armeabi-v7a',
  Abi.androidX64 => 'x86_64',
  _ => null,
};

final _abiInName = RegExp('arm64-v8a|armeabi-v7a|x86_64|x86');

/// Picks the package to install on a device with architecture [abi].
///
/// A package for the wrong architecture installs fine and then crashes, so
/// without a match only one that names no architecture at all will do.
ReleaseAsset? selectApk(List<ReleaseAsset> apks, String? abi) =>
    apks.where((apk) => abi != null && apk.name.contains(abi)).firstOrNull ??
    apks.where((apk) => !_abiInName.hasMatch(apk.name)).singleOrNull;
