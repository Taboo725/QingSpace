import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_info.dart';
import '../../core/repo/repo_host.dart';
import '../../core/utils/log.dart';
import 'release.dart';
import 'semantic_version.dart';

/// Finds newer releases of the app, and installs them where that is possible.
///
/// Requests are anonymous on purpose: releases are public, and the user's token
/// is for their own repository, not for this one.
class UpdateService {
  UpdateService(this._prefs, {http.Client? client})
    : _client = client ?? http.Client();

  final SharedPreferences _prefs;
  final http.Client _client;

  static const _lastCheckKey = 'update_last_check';
  static const _skippedVersionKey = 'update_skipped_version';
  static const _automaticKey = 'update_auto_check';
  static const _checkInterval = Duration(days: 1);
  static const _timeout = Duration(seconds: 15);

  static final _latestRelease = Uri.https(
    'api.github.com',
    '/repos/${AppInfo.repository}/releases/latest',
  );

  /// Whether to look for updates when the app starts.
  bool get checksAutomatically => _prefs.getBool(_automaticKey) ?? true;
  Future<void> setChecksAutomatically(bool value) =>
      _prefs.setBool(_automaticKey, value);

  /// Stops offering [release] on startup.
  Future<void> skip(Release release) =>
      _prefs.setString(_skippedVersionKey, '${release.version}');

  /// The latest release if it is newer than this build, or else null.
  Future<Release?> check() async {
    final response = await _client
        .get(
          _latestRelease,
          headers: const {'accept': 'application/vnd.github+json'},
        )
        .timeout(_timeout);
    if (response.statusCode == 404) return null; // nothing published yet
    if (response.statusCode != 200) throw RepoException(response.statusCode);

    final release = Release.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
    await _prefs.setInt(_lastCheckKey, DateTime.now().millisecondsSinceEpoch);
    final current = SemanticVersion.tryParse(AppInfo.version);
    final isNewer =
        release != null && current != null && release.version > current;
    return isNewer ? release : null;
  }

  /// Like [check], but at most once a day and never with an error. Leaves out
  /// a release that the user chose to skip.
  Future<Release?> checkInBackground() async {
    if (!checksAutomatically) return null;
    final lastCheck = DateTime.fromMillisecondsSinceEpoch(
      _prefs.getInt(_lastCheckKey) ?? 0,
    );
    if (DateTime.now().difference(lastCheck) < _checkInterval) return null;
    try {
      final release = await check();
      final isSkipped =
          '${release?.version}' == _prefs.getString(_skippedVersionKey);
      return isSkipped ? null : release;
    } catch (e) {
      logFailure('Could not check for updates', e);
      return null;
    }
  }

  /// Downloads [apk] and opens the system's installer on it.
  ///
  /// Emits the fraction downloaded so far, or null when the total is unknown.
  /// Cancelling the subscription abandons the download.
  Stream<double?> install(ReleaseAsset apk) async* {
    final response = await _client
        .send(http.Request('GET', Uri.parse(apk.url)))
        .timeout(_timeout);
    if (response.statusCode != 200) throw RepoException(response.statusCode);

    // The cache is the right place for it: once installed it is of no use.
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/${apk.name}');
    final sink = file.openWrite();
    final total = response.contentLength ?? apk.size;
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        yield total > 0 ? received / total : null;
      }
    } finally {
      await sink.close();
      if (received < total) await file.delete();
    }
    if (received < total) throw const HttpException('Download interrupted');

    final result = await OpenFilex.open(
      file.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) throw InstallerUnavailable();
  }

  void dispose() => _client.close();
}

/// The system would not open the downloaded package.
class InstallerUnavailable implements Exception {}
