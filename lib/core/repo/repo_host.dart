import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'git_hash.dart';
import 'repo_config.dart';

/// A file in the content repository and the git hash of its contents.
typedef RepoEntry = ({String path, String sha});

/// The contents of a text file, and their git hash.
typedef RepoText = ({String text, String sha});

/// Where a file's raw bytes can be downloaded, and the headers that takes.
typedef RawSource = ({Uri url, Map<String, String> headers});

/// Read access to one hosting provider's copy of the content repository.
///
/// GitHub and Gitee expose the same handful of REST endpoints; a provider only
/// has to say how to address and authenticate them.
abstract class RepoHost {
  RepoHost(this.config, this._client);

  final RepoConfig config;
  final http.Client _client;

  /// Name shown to the user.
  String get label;

  /// Address of [endpoint] under this repository's API root.
  @protected
  Uri api(String endpoint, [Map<String, String> query = const {}]);

  @protected
  Map<String, String> get headers;

  /// Places the image at [path] can be downloaded from, best first.
  List<RawSource> imageSources(String path);

  /// Hash of the commit at the tip of the configured branch.
  Future<String> headCommit() async {
    final branch = await getJson('branches/${config.branch}') as Map;
    return (branch['commit'] as Map)['sha'] as String;
  }

  /// Whether the repository has any commits, throwing if it is out of reach.
  ///
  /// A mistyped name, a missing branch, a token without access and a file that
  /// simply is not there are all reported as 404; this tells them apart.
  Future<bool> hasCommits() async {
    final branches = await getJson('branches', {'per_page': '100'}) as List;
    if (branches.isEmpty) return false;
    if (branches.any((branch) => (branch as Map)['name'] == config.branch)) {
      return true;
    }
    throw RepoException(404, 'No branch named ${config.branch}');
  }

  /// Files directly inside [directory]; empty when it does not exist yet.
  Future<List<RepoEntry>> list(String directory) => _orWhenMissing(() async {
    final entries = await getJson('contents/$directory', {
      'ref': config.branch,
    });
    return [
      for (final entry in (entries as List).cast<Map<String, dynamic>>())
        if (entry['type'] == 'file')
          (path: entry['path'] as String, sha: entry['sha'] as String),
    ];
  }, const []);

  /// Request for the raw contents of [path], at [ref] or the branch tip.
  @protected
  RawSource rawRequest(String path, {String? ref});

  /// The text file at [path], or null when there is none.
  Future<RepoText?> readText(String path, {String? ref}) =>
      _orWhenMissing(() async {
        final (:url, headers: extraHeaders) = rawRequest(path, ref: ref);
        final response = await send('GET', url, extraHeaders: extraHeaders);
        final bytes = response.bodyBytes;
        try {
          return (text: utf8.decode(bytes), sha: gitHash(bytes));
        } on FormatException {
          throw FormatException('$path is not UTF-8');
        }
      }, null);

  Future<T> _orWhenMissing<T>(Future<T> Function() request, T absent) async {
    try {
      return await request();
    } on RepoException catch (e) {
      if (!e.isNotFound) rethrow;
      await hasCommits();
      return absent;
    }
  }

  @protected
  Future<Object?> getJson(
    String endpoint, [
    Map<String, String> query = const {},
  ]) async {
    final response = await send('GET', api(endpoint, query));
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  /// Issues a request, throwing [RepoException] for anything but success.
  @protected
  Future<http.Response> send(
    String method,
    Uri url, {
    Map<String, String> extraHeaders = const {},
    Map<String, Object?>? body,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final request = http.Request(method, url)
      ..headers.addAll({...headers, ...extraHeaders});
    if (body != null) {
      request
        ..headers['content-type'] = 'application/json; charset=utf-8'
        ..body = jsonEncode(body);
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(timeout);
    if (response.statusCode >= 300) {
      throw RepoException(response.statusCode, response.body);
    }
    return response;
  }
}

/// A request the hosting provider answered with an error.
class RepoException implements Exception {
  const RepoException(this.statusCode, [this.detail = '']);

  final int statusCode;
  final String detail;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403 || statusCode == 429;
  bool get isNotFound => statusCode == 404;

  /// The write lost a race against another one.
  bool get isConflict => statusCode == 409 || statusCode == 422;

  @override
  String toString() => 'RepoException($statusCode): $detail';
}
