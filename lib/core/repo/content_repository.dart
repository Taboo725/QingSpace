import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart'
    show BaseCacheManager, CacheManager, Config;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/concurrency.dart';
import '../utils/log.dart';
import 'gitee_host.dart';
import 'github_host.dart';
import 'local_image.dart';
import 'repo_config.dart';
import 'repo_host.dart';

/// Which copy of the content the user wants to read from.
enum ReadSource { github, auto, gitee }

/// No content repository has been set up in Settings yet.
class RepoNotConfigured implements Exception {
  const RepoNotConfigured();
}

/// What was being changed no longer looks the way it did when it was read.
class StaleContent implements Exception {
  const StaleContent();
}

/// The user's content repository, wherever it is currently being read from.
///
/// GitHub is the source of truth and takes every write. Gitee, when set up, is
/// a mirror of it that only ever answers reads — so sync flows one way, and a
/// read the mirror cannot answer can always fall through to GitHub.
class ContentRepository extends ChangeNotifier {
  ContentRepository(
    this._prefs, {
    http.Client? client,
    BaseCacheManager? imageCache,
  }) : _client = client ?? http.Client(),
       _imageCache = imageCache ?? _defaultImageCache() {
    _source =
        ReadSource.values.asNameMap()[_prefs.getString(_sourceKey)] ??
        ReadSource.auto;
    _connect();
  }

  static const _sourceKey = 'data_source';
  static const _githubPrefix = 'github';
  static const _giteePrefix = 'gitee';
  static const _raceTimeout = Duration(seconds: 8);
  static const _downloadTimeout = Duration(minutes: 2);

  static CacheManager _defaultImageCache() => CacheManager(
    Config(
      'qingspace_images',
      stalePeriod: const Duration(days: 180),
      maxNrOfCacheObjects: 2000,
    ),
  );

  final SharedPreferences _prefs;
  final http.Client _client;
  final BaseCacheManager _imageCache;

  late GitHubHost _github;
  late GiteeHost _gitee;
  late RepoHost _active;
  late ReadSource _source;

  /// Settles once [_active] is final for the current settings.
  late Future<void> _selection;

  bool _hasWritten = false;

  RepoConfig get github => _github.config;
  RepoConfig get gitee => _gitee.config;
  ReadSource get source => _source;

  /// The host that reads are currently going to.
  RepoHost get active => _active;

  // ── Settings ──────────────────────────────────────────────────────────────

  Future<void> configureGitHub(RepoConfig config) =>
      _configure(_githubPrefix, config);

  Future<void> configureGitee(RepoConfig config) =>
      _configure(_giteePrefix, config);

  Future<void> _configure(String prefix, RepoConfig config) async {
    await config.save(_prefs, prefix);
    _connect();
    notifyListeners();
  }

  Future<void> setSource(ReadSource source) async {
    _source = source;
    _connect();
    notifyListeners();
    await _prefs.setString(_sourceKey, source.name);
  }

  /// Rebuilds the hosts from the stored settings and picks one to read from.
  ///
  /// Never waits for the network: the answer that needs none is used for the
  /// first frame, and "auto" then switches to whichever host replies first.
  void _connect() {
    _github = GitHubHost(RepoConfig.load(_prefs, _githubPrefix), _client);
    _gitee = GiteeHost(RepoConfig.load(_prefs, _giteePrefix), _client);

    final canChoose = github.isComplete && gitee.isComplete;
    final useMirror =
        gitee.isComplete && (!canChoose || _source == ReadSource.gitee);
    _active = useMirror ? _gitee : _github;
    _selection = canChoose && _source == ReadSource.auto
        ? _race([_github, _gitee])
        : Future.value();
  }

  Future<void> _race(List<RepoHost> hosts) async {
    final winner = await firstSuccess([
      for (final host in hosts) host.headCommit().then((_) => host),
    ]).timeout(_raceTimeout).catchError((_) => hosts.first);
    // The settings may have changed while the hosts were being tried.
    if (!hosts.contains(_active) || _active == winner) return;
    _active = winner;
    notifyListeners();
  }

  /// Throws unless the repository described by GitHub's settings is reachable.
  Future<void> checkGitHub() => _github.hasCommits();
  Future<void> checkGitee() => _gitee.hasCommits();

  /// The newest commit on each host, or null for one that did not answer.
  Future<({String? github, String? gitee})> compareHeads() async {
    Future<String?> head(RepoHost host) async {
      try {
        return await host.headCommit();
      } catch (e) {
        logFailure('${host.label} did not report its newest commit', e);
        return null;
      }
    }

    final (github, gitee) = await (head(_github), head(_gitee)).wait;
    return (github: github, gitee: gitee);
  }

  // ── Reading ───────────────────────────────────────────────────────────────

  Future<List<RepoEntry>> list(String directory) =>
      _read((host) => host.list(directory), isMiss: (files) => files.isEmpty);

  Future<RepoText?> readText(String path) =>
      _read((host) => host.readText(path), isMiss: (file) => file == null);

  /// Hosts to ask for content, the preferred one first.
  ///
  /// The mirror trails GitHub by a few minutes, so once this session has
  /// written something, text comes straight from GitHub. Images never change
  /// under the same name: finding one on the mirror is always good enough.
  Future<List<RepoHost>> _readers({required bool fresh}) async {
    await _selection;
    final skipMirror = fresh && _hasWritten;
    final hosts = [
      if (_active == _gitee && !skipMirror) _gitee,
      if (github.isComplete) _github,
    ];
    if (hosts.isEmpty) throw const RepoNotConfigured();
    return hosts;
  }

  Future<T> _read<T>(
    Future<T> Function(RepoHost host) request, {
    required bool Function(T result) isMiss,
  }) async {
    final hosts = await _readers(fresh: true);
    for (final host in hosts.take(hosts.length - 1)) {
      try {
        final result = await request(host);
        if (!isMiss(result)) return result;
      } catch (e) {
        logFailure('${host.label} could not answer, trying the next host', e);
      }
    }
    return request(hosts.last);
  }

  /// The image at [path] — in the repository, or a full URL — as a local file.
  ///
  /// Downloaded at most once. Every upload gets a name of its own, so a cached
  /// file cannot be out of date.
  Future<File> imageFile(String path) async {
    final cached = await _imageCache.getFileFromCache(_cacheKey(path));
    if (cached != null) return cached.file;
    // It may be wanted in several places, or sizes, at once.
    return _downloads[path] ??= _downloadSlots
        .run(() => _download(path))
        .whenComplete(() {
          // Not as an arrow function: it would return the very future that this
          // completes, and wait for it forever.
          _downloads.remove(path);
        });
  }

  final _downloads = <String, Future<File>>{};
  final _downloadSlots = Throttle(8);

  Future<File> _download(String path) async {
    final sources = _isUrl(path)
        // Someone else's server: it must never see the repository's token.
        ? [(url: Uri.parse(path), headers: const <String, String>{})]
        : [
            for (final host in await _readers(fresh: false))
              ...host.imageSources(path),
          ];
    Object? failure;
    for (final (:url, :headers) in sources) {
      try {
        final response = await _client
            .get(url, headers: headers)
            .timeout(_downloadTimeout);
        if (response.statusCode != 200) {
          throw RepoException(response.statusCode);
        }
        // Some networks answer everything with a web page of their own.
        final format = imageFormat(response.bodyBytes);
        if (format == null) throw FormatException('No picture at $path');
        return await _cacheImage(path, response.bodyBytes, format);
      } catch (e) {
        logFailure('No image from ${url.host}', e);
        failure = e;
      }
    }
    throw failure!;
  }

  Future<File> _cacheImage(String path, Uint8List bytes, String extension) =>
      _imageCache.putFile(
        path,
        bytes,
        key: _cacheKey(path),
        fileExtension: extension,
      );

  static bool _isUrl(String path) => path.startsWith(RegExp('https?://'));

  String _cacheKey(String path) =>
      _isUrl(path) ? path : '${github.owner}/${github.name}/$path';

  // ── Writing ───────────────────────────────────────────────────────────────

  /// Uploads [image], returning the change that adds it to a commit.
  ///
  /// It is named after [date] and its own content, e.g.
  /// `images/posts/2026.12.24_1f3870be.jpg`: recognisable when browsing the
  /// repository, and never the name of a different picture.
  Future<FileChange> stage(
    LocalImage image, {
    required String directory,
    required DateTime date,
  }) async {
    if (!github.isComplete) throw const RepoNotConfigured();
    final sha = image.sha ??= await _github.uploadBlob(image.bytes);
    final name = '${datePrefix(date)}${sha.substring(0, 8)}';
    final path = '$directory/$name.${image.extension}';

    // The mirror will not have it for a while, and this device already does.
    await _cacheImage(path, image.bytes, image.extension);
    return FileChange.place(path, sha);
  }

  /// Puts back the image at [path] after it was deleted, or returns null when
  /// this device does not have a copy.
  Future<FileChange?> restore(String path) async {
    final cached = await _imageCache.getFileFromCache(_cacheKey(path));
    if (cached == null) return null;
    final bytes = await cached.file.readAsBytes();
    return FileChange.place(path, await _github.uploadBlob(bytes));
  }

  /// The part of an image's file name that says which day it belongs to.
  static String datePrefix(DateTime date) =>
      '${DateFormat('yyyy.MM.dd').format(date)}_';

  /// See [GitHubHost.commit].
  Future<void> commit(String message, CommitBuilder build) async {
    if (!github.isComplete) throw const RepoNotConfigured();
    await _github.commit(message, build);
    _hasWritten = true;
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }
}
