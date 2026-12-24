import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:qing_space/core/repo/content_repository.dart';
import 'package:qing_space/core/repo/github_host.dart';
import 'package:qing_space/core/repo/local_image.dart';
import 'package:qing_space/core/repo/repo_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_hosts.dart';

const both = {...githubSettings, ...giteeSettings};
const mirrorFirst = {...both, 'data_source': 'gitee'};

void main() {
  group('settings', () {
    test('are read from where earlier versions stored them', () async {
      final repo = await openRepository(
        FakeHosts(),
        settings: {...both, 'github_branch': 'data', 'data_source': 'github'},
      );
      expect(
        repo.github,
        const RepoConfig(
          token: 'gh-token',
          owner: 'us',
          name: 'space',
          branch: 'data',
        ),
      );
      expect(repo.gitee.isComplete, isTrue);
      expect(repo.source, ReadSource.github);
    });

    test('take effect and are kept', () async {
      final repo = await openRepository(FakeHosts(), settings: {});
      await expectLater(repo.readText('a'), throwsA(isA<RepoNotConfigured>()));

      var notified = 0;
      repo.addListener(() => notified++);
      const config = RepoConfig(token: 'gh-token', owner: 'us', name: 'space');
      await repo.configureGitHub(config);
      expect(notified, 1);
      expect(await repo.readText('a'), isNull);

      final reopened = ContentRepository(
        await SharedPreferences.getInstance(),
        client: FakeHosts().client,
        imageCache: FakeImageCache(),
      );
      expect(reopened.github, config);
    });

    test('clearing the mirror goes back to GitHub at once', () async {
      final hosts = FakeHosts({'a': 'github'})..mirror = {'a': 'mirror'};
      final repo = await openRepository(hosts, settings: mirrorFirst);
      expect((await repo.readText('a'))!.text, 'mirror');
      await repo.configureGitee(const RepoConfig());
      expect(repo.active.label, 'GitHub');
      expect((await repo.readText('a'))!.text, 'github');
    });
  });

  group('choosing a host', () {
    test('automatically takes the one that answers', () async {
      final hosts = FakeHosts({'a': 'github'})
        ..mirror = {'a': 'mirror'}
        ..isOffline = true;
      final repo = await openRepository(hosts, settings: both);
      expect((await repo.readText('a'))!.text, 'mirror');
      expect(repo.active.label, 'Gitee');
    });

    test('settles for GitHub when neither answers', () async {
      final hosts = FakeHosts()..isOffline = true;
      final repo = await openRepository(hosts, settings: both);
      await expectLater(repo.readText('a'), throwsA(anything));
      expect(repo.active.label, 'GitHub');
    });
  });

  group('reading through the mirror', () {
    test('asks GitHub for what the mirror cannot provide', () async {
      final hosts = FakeHosts({'new': 'github', 'dir/x': '1'})..mirror = {};
      final repo = await openRepository(hosts, settings: mirrorFirst);
      expect((await repo.readText('new'))!.text, 'github');
      expect((await repo.list('dir')).single.path, 'dir/x');

      hosts.mirror = null; // unreachable
      expect((await repo.readText('new'))!.text, 'github');
    });

    test('stops once this session has written something newer', () async {
      final hosts = FakeHosts({'a': 'old'})..mirror = {'a': 'old'};
      final repo = await openRepository(hosts, settings: mirrorFirst);
      expect((await repo.readText('a'))!.text, 'old');
      await repo.commit(
        'Write',
        (_) async => const [FileChange.write('a', 'new')],
      );
      expect((await repo.readText('a'))!.text, 'new');
    });
  });

  group('images', () {
    test('are downloaded once, whichever host has them', () async {
      final hosts = FakeHosts({'images/a.png': onePixelPng})..mirror = {};
      final repo = await openRepository(hosts, settings: mirrorFirst);
      // The grid and the viewer may well ask at the same time.
      final files = await Future.wait([
        repo.imageFile('images/a.png'),
        repo.imageFile('images/a.png'),
      ]);
      expect(files.first.readAsBytesSync(), onePixelPng);
      expect(hosts.requestsTo('raw.githubusercontent.com'), hasLength(1));

      hosts.isOffline = true;
      final again = await repo.imageFile('images/a.png');
      expect(again.path, files.first.path);
    });

    test('come from the API where the CDN is blocked', () async {
      final hosts = FakeHosts({'images/a.png': onePixelPng});
      hosts.intercept = (request) =>
          request.url.host == 'raw.githubusercontent.com'
          ? http.Response('<html>Please sign in</html>', 200)
          : null;
      final repo = await openRepository(hosts);
      final file = await repo.imageFile('images/a.png');
      expect(file.readAsBytesSync(), onePixelPng);
    });

    test('that are really web pages are not kept', () async {
      final hosts = FakeHosts({'images/a.png': onePixelPng});
      hosts.intercept = (_) =>
          http.Response('<html>Please sign in</html>', 200);
      final repo = await openRepository(hosts);
      await expectLater(
        repo.imageFile('images/a.png'),
        throwsA(isA<FormatException>()),
      );
      hosts.intercept = null;
      final file = await repo.imageFile('images/a.png');
      expect(file.readAsBytesSync(), onePixelPng);
    });

    test('elsewhere on the web never see the token', () async {
      final hosts = FakeHosts();
      final repo = await openRepository(hosts, settings: both);
      await repo.imageFile('https://example.com/cat.png');
      final request = hosts.requestsTo('example.com').single;
      expect(request.headers.keys, isNot(contains('authorization')));
      expect('${request.url}', isNot(contains('token')));
    });

    test('are named after their date and content when uploaded', () async {
      final hosts = FakeHosts();
      final repo = await openRepository(hosts);
      Future<FileChange> stage(List<int> bytes) => repo.stage(
        LocalImage(Uint8List.fromList(bytes), 'jpg'),
        directory: 'images/posts',
        date: DateTime(2026, 12, 4),
      );
      final first = await stage([1]);
      final second = await stage([2]);
      expect(
        first.path,
        matches(r'^images/posts/2026\.12\.04_[0-9a-f]{8}\.jpg$'),
      );
      expect(second.path, isNot(first.path));
      expect((await stage([1])).path, first.path);

      // Available right away, before the mirror or even a commit has it.
      hosts.isOffline = true;
      expect((await repo.imageFile(first.path)).readAsBytesSync(), [1]);
    });

    test('are not uploaded again when saving is retried', () async {
      final hosts = FakeHosts();
      final repo = await openRepository(hosts);
      final image = LocalImage(Uint8List.fromList([1]), 'jpg');
      for (var i = 0; i < 2; i++) {
        await repo.stage(image, directory: 'images', date: DateTime(2026));
      }
      expect(
        hosts.requests.where((r) => r.url.path.endsWith('blobs')),
        hasLength(1),
      );
    });
  });

  test('the token of the mirror is kept out of the log', () async {
    final hosts = FakeHosts({'a': '1', 'images/a.png': onePixelPng});
    hosts.intercept = (request) => request.url.host == 'gitee.com'
        ? throw http.ClientException('Connection refused', request.url)
        : null;
    final log = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => log.add(message);
    addTearDown(() => debugPrint = print);

    final repo = await openRepository(hosts, settings: mirrorFirst);
    await repo.readText('a');
    await repo.imageFile('images/a.png');
    await repo.compareHeads();
    expect(log.join(), contains('gitee.com'));
    expect(log.join(), isNot(contains('ge-token')));
  });

  test('compares the newest commits of both hosts', () async {
    final hosts = FakeHosts()..mirror = {};
    final repo = await openRepository(hosts, settings: both);
    final heads = await repo.compareHeads();
    expect(heads.github, isNotNull);
    expect(heads.gitee, 'mirror-head');

    hosts.mirror = null;
    expect((await repo.compareHeads()).gitee, isNull);
  });
}
