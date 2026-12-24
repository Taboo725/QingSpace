import 'repo_host.dart';

/// The optional read-only mirror, for users on a slow connection to GitHub.
class GiteeHost extends RepoHost {
  GiteeHost(super.config, super.client);

  @override
  String get label => 'Gitee';

  // Gitee answers header-authenticated reads of a private repository with 404,
  // so the token travels as a query parameter instead.
  @override
  Uri api(String endpoint, [Map<String, String> query = const {}]) => Uri.https(
    'gitee.com',
    '/api/v5/repos/${config.owner}/${config.name}/$endpoint',
    {...query, 'access_token': config.token},
  );

  @override
  Map<String, String> get headers => const {};

  @override
  RawSource rawRequest(String path, {String? ref}) =>
      (url: api('raw/$path', {'ref': ref ?? config.branch}), headers: const {});

  @override
  List<RawSource> imageSources(String path) => [rawRequest(path)];
}
