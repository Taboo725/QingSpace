import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:qing_space/core/repo/git_hash.dart';
import 'package:qing_space/core/repo/github_host.dart';
import 'package:qing_space/core/repo/repo_config.dart';
import 'package:qing_space/core/repo/repo_host.dart';

import '../support/fake_hosts.dart';

const config = RepoConfig(token: 'gh-token', owner: 'us', name: 'space');

GitHubHost connect(FakeHosts hosts, [RepoConfig config = config]) =>
    GitHubHost(config, hosts.client);

Matcher failsWith(int status) => throwsA(
  isA<RepoException>().having((e) => e.statusCode, 'statusCode', status),
);

void main() {
  group('commit', () {
    test('applies all changes at once', () async {
      final hosts = FakeHosts({'a.md': 'old', 'gone.md': 'x', 'kept.md': 'k'});
      final github = connect(hosts);
      final sha = await github.uploadBlob(Uint8List.fromList([1, 2, 3]));

      await github.commit(
        'Change things',
        (_) async => [
          const FileChange.write('a.md', 'new 内容'),
          FileChange.place('images/x.png', sha),
          const FileChange.delete('gone.md'),
        ],
      );

      expect(hosts.messages, ['start', 'Change things']);
      expect(
        hosts.files.keys,
        unorderedEquals(['a.md', 'kept.md', 'images/x.png']),
      );
      expect(hosts.files['a.md'], 'new 内容');
      expect(hosts.bytesOf('images/x.png'), [1, 2, 3]);
    });

    test('starts over when someone else pushes first', () async {
      final hosts = FakeHosts({'list': 'a'});
      hosts.beforeNextPush = () => hosts.push({'list': 'a,b'});
      var attempts = 0;

      await connect(hosts).commit('Add c', (tip) async {
        attempts++;
        return [FileChange.write('list', '${await tip.readText('list')},c')];
      });

      expect(attempts, 2);
      expect(hosts.files['list'], 'a,b,c', reason: 'neither change is lost');
      expect(hosts.messages, ['start', 'elsewhere', 'Add c']);
    });

    test('moves a file by its hash, without downloading it', () async {
      final hosts = FakeHosts({'old.jpg': 'pixels'});
      await connect(hosts).commit('Move', (tip) async {
        final sha = (await tip.files)['old.jpg']!;
        return [
          FileChange.place('new.jpg', sha),
          const FileChange.delete('old.jpg'),
        ];
      });
      expect(hosts.files, {'new.jpg': 'pixels'});
      expect(
        hosts.requests.where((r) => r.url.path.contains('contents')),
        isEmpty,
      );
    });

    test('does not mind deleting what is already gone', () async {
      final hosts = FakeHosts({'a': '1'});
      await connect(hosts).commit(
        'Tidy up',
        (_) async => const [
          FileChange.write('a', '2'),
          FileChange.delete('missing.jpg'),
        ],
      );
      expect(hosts.files, {'a': '2'});

      await connect(
        hosts,
      ).commit('Nothing', (_) async => const [FileChange.delete('missing')]);
      expect(hosts.messages, ['start', 'Tidy up'], reason: 'no empty commit');
    });

    test('is not repeated when only the confirmation gets lost', () async {
      final hosts = FakeHosts({'list': 'a'});
      hosts.onAnswer = (request) {
        if (request.method != 'PATCH') return;
        hosts.onAnswer = null;
        throw http.ClientException('Connection closed');
      };
      await connect(hosts).commit(
        'Add b',
        (tip) async => [
          FileChange.write('list', '${await tip.readText('list')},b'),
        ],
      );
      expect(hosts.files['list'], 'a,b');
      expect(hosts.messages, ['start', 'Add b']);
    });

    test('fails when the request itself gets lost', () async {
      final hosts = FakeHosts({'list': 'a'});
      hosts.intercept = (request) => request.method == 'PATCH'
          ? throw http.ClientException('Connection refused')
          : null;
      await expectLater(
        connect(
          hosts,
        ).commit('Add b', (_) async => const [FileChange.write('list', 'a,b')]),
        throwsA(isA<http.ClientException>()),
      );
      expect(hosts.files['list'], 'a');
    });

    test('takes uploads into an empty repository, several at once', () async {
      final hosts = FakeHosts(const {}, true);
      final github = connect(hosts);
      final hashes = await Future.wait([
        for (var i = 0; i < 3; i++) github.uploadBlob(Uint8List.fromList([i])),
      ]);
      await github.commit(
        'Hello',
        (_) async => [
          for (final (index, sha) in hashes.indexed)
            FileChange.place('$index.png', sha),
        ],
      );
      expect(hosts.messages, ['Initial commit', 'Hello']);
      expect(hosts.bytesOf('2.png'), [2]);
    });

    test('gives an empty repository its first commit', () async {
      final hosts = FakeHosts(const {}, true);
      await connect(hosts).commit(
        'Hello',
        (tip) async => [
          FileChange.write('a', await tip.readText('a') ?? 'new'),
        ],
      );
      expect(hosts.messages, ['Initial commit', 'Hello']);
      expect(hosts.files['a'], 'new');
    });
  });

  test('hashes are those of git', () {
    // As printed by `git hash-object --stdin`.
    expect(gitHash([]), 'e69de29bb2d1d6434b8b29ae775ad8c2e48c5391');
    expect(
      gitHash('hello'.codeUnits),
      'b6fc4c620b67d95f953a5c1c1230aaab5db5a1b0',
    );
  });

  group('reading', () {
    test('escapes paths', () async {
      const path = 'data/posts/C# 与 50% 的 我们?.md';
      final hosts = FakeHosts({path: 'text'});
      expect((await connect(hosts).readText(path))!.text, 'text');
      expect((await connect(hosts).list('data/posts')).single.path, path);
    });

    test('tells a missing file from a missing repository', () async {
      final hosts = FakeHosts({'a': '1'});
      expect(await connect(hosts).readText('data/moments.yml'), isNull);
      expect(await connect(hosts).list('data/posts'), isEmpty);

      const typo = RepoConfig(token: 'gh-token', owner: 'us', name: 'spcae');
      await expectLater(connect(hosts, typo).readText('a'), failsWith(404));
      await expectLater(connect(hosts, typo).list('data'), failsWith(404));

      const branch = RepoConfig(
        token: 'gh-token',
        owner: 'us',
        name: 'space',
        branch: 'master',
      );
      await expectLater(connect(hosts, branch).hasCommits(), failsWith(404));
    });

    test('lists directories with more files than one response holds', () async {
      final hosts = FakeHosts({
        for (var i = 0; i < 1200; i++) 'data/posts/$i.md': '',
        'data/posts/drafts/x.md': '',
      });
      expect(await connect(hosts).list('data/posts'), hasLength(1200));
    });

    test('finds a brand-new repository empty, not broken', () async {
      final hosts = FakeHosts(const {}, true);
      expect(await connect(hosts).list('data/posts'), isEmpty);
      expect(await connect(hosts).hasCommits(), isFalse);
    });

    test(
      'reports a rejected token',
      () => expectLater(
        connect(
          FakeHosts(),
          const RepoConfig(token: 'bad', owner: 'us', name: 'space'),
        ).list('data/posts'),
        failsWith(401),
      ),
    );
  });
}
