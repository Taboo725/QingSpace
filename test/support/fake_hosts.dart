import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:file/file.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qing_space/core/repo/content_repository.dart';
import 'package:qing_space/core/repo/git_hash.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'temporary_directory.dart';

/// Settings that point at the repository in [FakeHosts].
const githubSettings = {
  'github_token': 'gh-token',
  'github_user': 'us',
  'github_repo': 'space',
};
const giteeSettings = {
  'gitee_token': 'ge-token',
  'gitee_user': 'us',
  'gitee_repo': 'space',
};

/// A content repository on GitHub and its mirror on Gitee, kept in memory.
///
/// GitHub's side enforces the rules that matter: a branch only moves forward,
/// deleting a file that is not there fails, and nothing is visible until a
/// commit points at it.
class FakeHosts {
  FakeHosts([Map<String, Object> files = const {}, this._isEmptyRepo = false]) {
    if (!_isEmptyRepo) push(files, message: 'start');
  }

  bool _isEmptyRepo;

  final _blobs = <String, List<int>>{};
  final _trees = <String, Map<String, String>>{};
  final _commits = <String, ({String tree, String? parent, String message})>{};
  String? _head;

  /// What the mirror holds; null while it is unreachable.
  Map<String, Object>? mirror;

  /// Every request received, oldest first.
  final requests = <http.BaseRequest>[];

  /// Runs once, just before the next attempt to move the branch.
  void Function()? beforeNextPush;

  /// Makes GitHub unreachable.
  bool isOffline = false;

  /// Answers a request in place of the hosts, unless it returns null.
  FutureOr<http.Response?> Function(http.Request request)? intercept;

  /// Runs after a request has taken effect, and may throw to lose the answer.
  void Function(http.Request request)? onAnswer;

  late final http.Client client = MockClient(_respond);

  /// Subjects of all commits, oldest first.
  List<String> get messages {
    final messages = <String>[];
    for (var sha = _head; sha != null; sha = _commits[sha]!.parent) {
      messages.insert(0, _commits[sha]!.message);
    }
    return messages;
  }

  /// Text of every file at the tip of the branch.
  Map<String, String> get files => {
    for (final MapEntry(:key, :value) in _tree.entries)
      key: utf8.decode(_blobs[value]!, allowMalformed: true),
  };

  List<int>? bytesOf(String path) => _blobs[_tree[path]];

  Map<String, String> get _tree => _trees[_commits[_head]?.tree] ?? {};

  /// Commits [changes] directly, as another device would. Null deletes.
  void push(Map<String, Object?> changes, {String message = 'elsewhere'}) {
    final tree = {..._tree};
    changes.forEach((path, content) {
      if (content == null) {
        tree.remove(path);
      } else {
        tree[path] = _store(
          content is String ? utf8.encode(content) : content as List<int>,
        );
      }
    });
    _head = _commit(_addTree(tree), _head, message);
    _isEmptyRepo = false;
  }

  Iterable<http.BaseRequest> requestsTo(String host) =>
      requests.where((request) => request.url.host == host);

  // ── Git objects ───────────────────────────────────────────────────────────

  String _store(List<int> bytes) {
    final sha = gitHash(bytes);
    _blobs[sha] = bytes;
    return sha;
  }

  String _addTree(Map<String, String> tree) {
    final sha = gitHash(utf8.encode('tree ${jsonEncode(tree)}'));
    _trees[sha] = tree;
    return sha;
  }

  String _commit(String tree, String? parent, String message) {
    final sha = gitHash(utf8.encode('commit $tree $parent $message'));
    _commits[sha] = (tree: tree, parent: parent, message: message);
    return sha;
  }

  // ── Serving ───────────────────────────────────────────────────────────────

  Future<http.Response> _respond(http.Request request) async {
    requests.add(request);
    if (await intercept?.call(request) case final response?) return response;
    final response = _answer(request);
    onAnswer?.call(request);
    return response;
  }

  http.Response _answer(http.Request request) {
    switch (request.url.host) {
      case 'api.github.com':
        if (isOffline) throw const io.SocketException('offline');
        if (request.headers['authorization'] != 'Bearer gh-token') {
          return _json({'message': 'Bad credentials'}, 401);
        }
        return _github(request);
      case 'raw.githubusercontent.com':
        if (isOffline) throw const io.SocketException('offline');
        final path = request.url.pathSegments.skip(3).join('/');
        return _bytes(bytesOf(path));
      case 'gitee.com':
        return _gitee(request);
      default:
        return http.Response.bytes(onePixelPng, 200);
    }
  }

  http.Response _github(http.Request request) {
    final segments = request.url.pathSegments;
    if (segments.take(3).join('/') != 'repos/us/space') return _notFound();
    final endpoint = segments.skip(3).join('/');
    final body = request.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;

    switch ((request.method, endpoint)) {
      case ('GET', 'branches'):
        return _json([
          if (!_isEmptyRepo) {'name': 'main'},
        ]);
      case ('GET', 'branches/main') when !_isEmptyRepo:
        return _json({
          'commit': {
            'sha': _head,
            'commit': {
              'tree': {'sha': _commits[_head]!.tree},
            },
          },
        });
      case ('POST', _) when _isEmptyRepo:
        return _json({'message': 'Git Repository is empty.'}, 409);
      case ('GET', _) when endpoint.startsWith('git/blobs/'):
        return _bytes(_blobs[endpoint.substring(10)]);
      case ('POST', 'git/blobs'):
        return _created(_store(base64Decode(body['content'] as String)));
      case ('POST', 'git/trees'):
        final tree = {..._trees[body['base_tree']]!};
        for (final entry in (body['tree'] as List).cast<Map>()) {
          final path = entry['path'] as String;
          if (entry['content'] case final String text) {
            tree[path] = _store(utf8.encode(text));
          } else if (entry['sha'] case final String sha) {
            if (!_blobs.containsKey(sha)) return _json({}, 422);
            tree[path] = sha;
          } else if (tree.remove(path) == null) {
            return _json({'message': 'BadObjectState'}, 422);
          }
        }
        return _created(_addTree(tree));
      case ('POST', 'git/commits'):
        return _created(
          _commit(
            body['tree'] as String,
            (body['parents'] as List).single as String,
            body['message'] as String,
          ),
        );
      case ('PATCH', 'git/refs/heads/main'):
        final interruption = beforeNextPush;
        beforeNextPush = null;
        interruption?.call();
        if (_commits[body['sha']]!.parent != _head) {
          return _json({'message': 'Update is not a fast forward'}, 422);
        }
        _head = body['sha'] as String;
        return _json({});
      case ('PUT', _) when endpoint.startsWith('contents/') && _isEmptyRepo:
        push({
          endpoint.substring(9): base64Decode(body['content'] as String),
        }, message: body['message'] as String);
        return _json({}, 201);
      case ('GET', _) when endpoint.startsWith('git/trees/'):
        return _json({
          'tree': [
            for (final MapEntry(:key, :value)
                in _trees[endpoint.substring(10)]!.entries)
              {'path': key, 'type': 'blob', 'sha': value},
          ],
        });
      case ('GET', _) when endpoint.startsWith('contents/'):
        final path = endpoint.substring(9);
        final ref = request.url.queryParameters['ref'];
        final tree = ref == 'main' ? _tree : _trees[_commits[ref]?.tree] ?? {};
        return request.headers['accept']!.contains('raw')
            ? _bytes(_blobs[tree[path]])
            : _listing(path, tree);
    }
    return _notFound();
  }

  http.Response _gitee(http.Request request) {
    final mirror = this.mirror;
    if (mirror == null) throw const io.SocketException('unreachable');
    final endpoint = request.url.pathSegments.skip(5).join('/');
    if (endpoint == 'branches/main') {
      return _json({
        'commit': {'sha': 'mirror-head'},
      });
    }
    if (endpoint == 'branches') {
      return _json([
        {'name': 'main'},
      ]);
    }
    final contents = {
      for (final MapEntry(:key, :value) in mirror.entries)
        key: value is String ? utf8.encode(value) : value as List<int>,
    };
    if (endpoint.startsWith('raw/')) {
      return _bytes(contents[endpoint.substring(4)]);
    }
    return _listing(
      endpoint.substring('contents/'.length),
      contents.map((path, bytes) => MapEntry(path, gitHash(bytes))),
      whenMissing: _json([]),
    );
  }

  http.Response _listing(
    String directory,
    Map<String, String> tree, {
    http.Response? whenMissing,
  }) {
    final entries = [
      for (final MapEntry(key: path, value: sha) in tree.entries)
        if (path.startsWith('$directory/') &&
            !path.substring(directory.length + 1).contains('/'))
          {'type': 'file', 'path': path, 'sha': sha},
    ];
    return entries.isEmpty
        ? whenMissing ?? _notFound()
        : _json(entries.take(1000).toList());
  }

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
  static http.Response _created(String sha) => _json({'sha': sha}, 201);
  static http.Response _notFound() => _json({'message': 'Not Found'}, 404);
  static http.Response _bytes(List<int>? bytes) =>
      bytes == null ? _notFound() : http.Response.bytes(bytes, 200);
}

/// Opens a [ContentRepository] on [hosts] with the given [settings].
Future<ContentRepository> openRepository(
  FakeHosts hosts, {
  Map<String, Object> settings = githubSettings,
}) async {
  SharedPreferences.setMockInitialValues(settings);
  return ContentRepository(
    await SharedPreferences.getInstance(),
    client: hosts.client,
    imageCache: FakeImageCache(),
  );
}

/// An image cache that keeps its files in a temporary directory.
class FakeImageCache implements BaseCacheManager {
  late final _directory = temporaryDirectory();
  final _files = <String, File>{};

  Iterable<String> get keys => _files.keys;

  @override
  Future<FileInfo?> getFileFromCache(
    String key, {
    bool ignoreMemCache = false,
  }) async => switch (_files[key]) {
    final file? => FileInfo(file, FileSource.Cache, DateTime(2100), key),
    null => null,
  };

  @override
  Future<File> putFile(
    String url,
    Uint8List fileBytes, {
    String? key,
    String? eTag,
    Duration maxAge = const Duration(days: 30),
    String fileExtension = 'file',
  }) async =>
      _files[key ?? url] = _directory.childFile('${_files.length}')
        ..writeAsBytesSync(fileBytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The smallest picture there is.
final onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9Q'
  'DwADhgGAWjR9awAAAABJRU5ErkJggg==',
);
