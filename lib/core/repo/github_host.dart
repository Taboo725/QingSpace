import 'dart:convert';
import 'dart:typed_data';

import 'repo_host.dart';

/// What a commit does to one path.
class FileChange {
  /// Creates or overwrites [path] with [text].
  const FileChange.write(this.path, String this.text) : sha = null;

  /// Puts the blob [sha], which must already be in the repository, at [path].
  const FileChange.place(this.path, String this.sha) : text = null;

  /// Removes [path]. Deleting a file that is already gone is not an error.
  const FileChange.delete(this.path) : text = null, sha = null;

  final String path;
  final String? text;
  final String? sha;

  bool get isDeletion => text == null && sha == null;
}

/// The branch as it stood when a commit was started.
class RepoSnapshot {
  RepoSnapshot._(this._host, this._commit, this._tree);

  final GitHubHost _host;
  final String _commit;
  final String _tree;

  /// Contents of the text file at [path], or null when there is none.
  Future<String?> readText(String path) async {
    final file = await _host.readText(path, ref: _commit);
    if (file != null) return file.text;
    // "Not found" is also what GitHub says about a commit that it has only just
    // received. Whoever took that for an empty file would overwrite it.
    final sha = (await files)[path];
    return sha == null ? null : _host._readBlob(sha);
  }

  /// The hash of every file in the repository, by path.
  late final Future<Map<String, String>> files = _host._files(_tree);
}

/// Works out the changes to commit on top of [tip].
typedef CommitBuilder = Future<List<FileChange>> Function(RepoSnapshot tip);

/// The source of truth: every write goes here, as one atomic commit.
class GitHubHost extends RepoHost {
  GitHubHost(super.config, super.client);

  static const _maxAttempts = 3;
  static const _listingLimit = 1000;
  static const _uploadTimeout = Duration(minutes: 5);
  static const _rawMediaType = 'application/vnd.github.raw+json';

  @override
  String get label => 'GitHub';

  @override
  Uri api(String endpoint, [Map<String, String> query = const {}]) => Uri.https(
    'api.github.com',
    '/repos/${config.owner}/${config.name}/$endpoint',
    query.isEmpty ? null : query,
  );

  @override
  Map<String, String> get headers => {
    'authorization': 'Bearer ${config.token}',
    'accept': 'application/vnd.github+json',
  };

  @override
  RawSource rawRequest(String path, {String? ref}) => (
    url: api('contents/$path', {'ref': ref ?? config.branch}),
    headers: {...headers, 'accept': _rawMediaType},
  );

  /// The CDN first, because it is faster and not rate limited; then the API,
  /// which stays reachable on networks where the CDN's domain is blocked.
  @override
  List<RawSource> imageSources(String path) => [
    (
      url: Uri.https(
        'raw.githubusercontent.com',
        '/${config.owner}/${config.name}/${config.branch}/$path',
      ),
      headers: {'authorization': 'Bearer ${config.token}'},
    ),
    rawRequest(path),
  ];

  /// The listing leaves out everything past its limit without saying so, in
  /// which case the rest has to be found among all files of the repository.
  @override
  Future<List<RepoEntry>> list(String directory) async {
    final entries = await super.list(directory);
    if (entries.length < _listingLimit) return entries;
    final files = await (await _readTip()).files;
    return [
      for (final MapEntry(key: path, value: sha) in files.entries)
        if (path.startsWith('$directory/') &&
            !path.contains('/', directory.length + 1))
          (path: path, sha: sha),
    ];
  }

  // ── Writing ───────────────────────────────────────────────────────────────

  /// Uploads [bytes] and returns their hash, ready for [FileChange.place].
  ///
  /// Nothing refers to the blob until a commit does, so an upload that is never
  /// used leaves no trace in the repository.
  Future<String> uploadBlob(Uint8List bytes) => _evenWhenEmpty(
    () => _create('git/blobs', {
      'content': base64Encode(bytes),
      'encoding': 'base64',
    }, timeout: _uploadTimeout),
  );

  Future<String> _readBlob(String sha) async {
    final response = await send(
      'GET',
      api('git/blobs/$sha'),
      extraHeaders: {'accept': _rawMediaType},
    );
    return utf8.decode(response.bodyBytes);
  }

  /// Applies the changes [build] asks for to the branch, as a single commit.
  ///
  /// If someone else pushes in the meantime GitHub refuses to move the branch,
  /// and [build] runs again on top of their work — so it must derive its
  /// changes from the snapshot it is given, not from what the app last read.
  Future<void> commit(String message, CommitBuilder build) async {
    for (var attempt = 0; attempt < _maxAttempts; attempt++) {
      final tip = await _evenWhenEmpty(_readTip);
      final changes = await _withoutNoOps(await build(tip), tip);
      if (changes.isEmpty) return;

      final tree = await _create('git/trees', {
        'base_tree': tip._tree,
        'tree': [
          for (final change in changes)
            {
              'path': change.path,
              'mode': '100644',
              'type': 'blob',
              // A null hash is how the API spells "delete".
              if (change.text case final text?)
                'content': text
              else
                'sha': change.sha,
            },
        ],
      });
      final commit = await _create('git/commits', {
        'message': message,
        'tree': tree,
        'parents': [tip._commit],
      });
      if (await _moveBranch(commit)) return;
    }
    throw const RepoException(409, 'The branch would not stop moving');
  }

  /// Makes [commit] the tip of the branch, unless someone else was faster.
  Future<bool> _moveBranch(String commit) async {
    try {
      await send(
        'PATCH',
        api('git/refs/heads/${config.branch}'),
        body: {'sha': commit},
      );
      return true;
    } catch (e) {
      if (e is RepoException && e.isConflict) return false;
      // Perhaps the request got through and only the answer was lost. Without
      // looking, the user would try again and end up with everything twice.
      if (await _isTip(commit)) return true;
      rethrow;
    }
  }

  Future<bool> _isTip(String commit) async {
    try {
      return await headCommit() == commit;
    } catch (_) {
      return false;
    }
  }

  /// Runs [request], and again once the repository has a first commit if that
  /// was what it lacked: GitHub turns away nearly everything before.
  Future<T> _evenWhenEmpty<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on RepoException catch (e) {
      if (!e.isNotFound && e.statusCode != 409) rethrow;
      if (!await hasCommits()) {
        await (_firstCommit ??= _createFirstCommit());
      }
      return request();
    }
  }

  /// Shared by uploads that find the repository empty at the same time.
  Future<void>? _firstCommit;

  Future<void> _createFirstCommit() async {
    try {
      await send(
        'PUT',
        api('contents/README.md'),
        body: {
          'message': 'Initial commit',
          'content': base64Encode(utf8.encode('# ${config.name}\n')),
          'branch': config.branch,
        },
      );
    } finally {
      _firstCommit = null;
    }
  }

  Future<RepoSnapshot> _readTip() async {
    final branch = await getJson('branches/${config.branch}') as Map;
    final commit = branch['commit'] as Map;
    final tree = (commit['commit'] as Map)['tree'] as Map;
    return RepoSnapshot._(this, commit['sha'] as String, tree['sha'] as String);
  }

  Future<Map<String, String>> _files(String tree) async {
    final listing = await getJson('git/trees/$tree', {'recursive': '1'}) as Map;
    return {
      for (final entry in (listing['tree'] as List).cast<Map>())
        if (entry['type'] == 'blob')
          entry['path'] as String: entry['sha'] as String,
    };
  }

  /// GitHub rejects a whole tree over one deletion of a missing file.
  Future<List<FileChange>> _withoutNoOps(
    List<FileChange> changes,
    RepoSnapshot tip,
  ) async {
    if (!changes.any((change) => change.isDeletion)) return changes;
    final files = await tip.files;
    return [
      for (final change in changes)
        if (!change.isDeletion || files.containsKey(change.path)) change,
    ];
  }

  Future<String> _create(
    String endpoint,
    Map<String, Object?> body, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final response = await send(
      'POST',
      api(endpoint),
      body: body,
      timeout: timeout,
    );
    return (jsonDecode(response.body) as Map)['sha'] as String;
  }
}
