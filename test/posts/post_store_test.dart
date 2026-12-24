import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:qing_space/core/repo/content_repository.dart';
import 'package:qing_space/core/repo/local_image.dart';
import 'package:qing_space/features/posts/post.dart';
import 'package:qing_space/features/posts/post_store.dart';

import '../support/fake_hosts.dart';

const files = {
  'data/posts/slug.md':
      '---\ntitle: Spring\nid: 7\ndate: 2025-04-29\ncategory: Diaries\n---\n\n'
      'Text\n\n![](/images/posts/1.jpg)\n\n![](/images/posts/shared.jpg)\n',
  'data/posts/Letter.md':
      '---\ntitle: Letter\ndate: 2026-01-01\ncategory: Letters\n---\n\n'
      '![](/images/posts/shared.jpg)\n',
  'data/posts/notes.txt': 'not a post',
  'images/posts/1.jpg': 'one',
  'images/posts/shared.jpg': 'shared',
};

Future<(PostStore, FakeHosts, ContentRepository)> open([
  Map<String, Object> files = files,
]) async {
  final hosts = FakeHosts(files);
  final repo = await openRepository(hosts);
  final store = PostStore(repo);
  await store.load();
  return (store, hosts, repo);
}

void main() {
  test('lists posts newest first, and by category', () async {
    final (store, _, _) = await open();
    expect(store.items.map((post) => post.title), ['Letter', 'Spring']);
    expect(store.inCategory(.diaries).single.title, 'Spring');
    expect(store.inCategory(null), hasLength(2));
  });

  test('downloads only what has changed', () async {
    final (store, hosts, _) = await open();
    hosts.push({'data/posts/Letter.md': '---\ntitle: Changed\n---\n'});
    hosts.requests.clear();
    await store.refresh();
    expect(store.items.map((post) => post.title), contains('Changed'));
    expect(hosts.requests, hasLength(2), reason: 'the listing and one post');
  });

  test('numbers new posts after all existing ones', () async {
    final (store, _, _) = await open();
    expect(store.nextId, 8);
    expect((await open({})).$1.nextId, 1);
  });

  test('does not guess a number when the others are unknown', () async {
    final hosts = FakeHosts(files)..isOffline = true;
    final store = PostStore(await openRepository(hosts));
    await store.load();
    expect(store.nextId, isNull);
  });

  test('shows the others too after saving while they load', () async {
    final hosts = FakeHosts(files);
    final store = PostStore(await openRepository(hosts));
    final listed = Completer<void>();
    hosts.intercept = (request) async {
      if (request.url.path.endsWith('contents/data/posts')) await listed.future;
      return null;
    };
    final loading = store.load();
    await store.save(Post.parse('---\ntitle: New\n---\n'));
    listed.complete();
    await loading;
    expect(
      store.items.map((post) => post.title),
      unorderedEquals(['New', 'Letter', 'Spring']),
    );
  });

  test(
    'leaves out a post that cannot be found, and does not blank it',
    () async {
      final hosts = FakeHosts(files);
      hosts.intercept = (request) => request.url.path.endsWith('Letter.md')
          ? http.Response('', 404)
          : null;
      final store = PostStore(await openRepository(hosts));
      await store.load();
      expect(store.items.map((post) => post.title), ['Spring']);

      hosts.intercept = null;
      await store.refresh();
      expect(store.items.map((post) => post.title), ['Letter', 'Spring']);
    },
  );

  test('lists files it cannot read, and all the others as usual', () async {
    final (store, hosts, _) = await open({
      ...files,
      'data/posts/照片.md': [0xD5, 0xD5, 0xC6, 0xAC], // the same in GBK
      'data/posts/quote.md': '---\ntitle: "open\n---\n\nText',
    });
    expect(store.items, hasLength(4));
    final unreadable = store.items.where((post) => post.problem != null);
    expect(unreadable.map((post) => post.title), {'照片', 'quote'});
    expect(store.inCategory(.diaries), containsAll(unreadable));
    await store.delete(unreadable.first);
    expect(hosts.files, hasLength(files.length + 1));
  });

  test('saves a new post with its images in one commit', () async {
    final (store, hosts, repo) = await open();
    final upload = await repo.stage(
      LocalImage(Uint8List.fromList([1]), 'jpg'),
      directory: 'images/posts',
      date: DateTime(2026, 2, 3),
    );
    final post = Post.parse('---\ntitle: New\n---\n\n![](/${upload.path})');
    final saved = await store.save(post, uploads: [upload]);
    expect(saved.path, 'data/posts/New.md');
    expect(hosts.files[saved.path], saved.toMarkdown());
    expect(hosts.bytesOf(upload.path), [1]);
    expect(hosts.messages, ['start', 'Add post: New']);
    expect(store.items, contains(saved));
  });

  test('never writes over another post with the same title', () async {
    final (store, hosts, _) = await open();
    final saved = await store.save(Post.parse('---\ntitle: letter\n---\n'));
    expect(saved.path, 'data/posts/letter-2.md');
    expect(hosts.files['data/posts/Letter.md'], files['data/posts/Letter.md']);

    // Not even if this device has not seen the other one.
    hosts.push({'data/posts/Unseen.md': 'x'});
    final other = await store.save(Post.parse('---\ntitle: Unseen\n---\n'));
    expect(other.path, 'data/posts/Unseen-2.md');
  });

  group('editing', () {
    test('keeps the file where it is while the title stays', () async {
      final (store, hosts, _) = await open();
      final post = store.inCategory(.diaries).single;
      final saved = await store.save(
        post.copyWith(body: '${post.body}\n\nMore'),
        original: post,
      );
      expect(saved.path, 'data/posts/slug.md');
      expect(hosts.files[saved.path], endsWith('More\n'));
      expect(store.items, hasLength(2));
    });

    test('moves the file with the title and drops unused images', () async {
      final (store, hosts, _) = await open();
      final post = store.inCategory(.diaries).single;
      final saved = await store.save(
        post.copyWith(meta: post.meta.merge({'title': 'Summer'}), body: 'Text'),
        original: post,
      );
      expect(saved.path, 'data/posts/Summer.md');
      expect(hosts.files.keys, isNot(contains(post.path)));
      expect(hosts.files.keys, isNot(contains('images/posts/1.jpg')));
      expect(
        hosts.files.keys,
        contains('images/posts/shared.jpg'),
        reason: 'another post still shows it',
      );
      expect(store.items.map((post) => post.title), ['Letter', 'Summer']);
      expect(hosts.messages, ['start', 'Update post: Summer']);
    });

    test('does not silently undo changes made elsewhere', () async {
      final (store, hosts, _) = await open();
      final post = store.inCategory(.diaries).single;
      hosts.push({post.path: '---\ntitle: Spring\n---\n\nPartner’s version\n'});
      final mine = post.copyWith(body: 'Mine');

      await expectLater(
        store.save(mine, original: post),
        throwsA(isA<StaleContent>()),
      );
      expect(hosts.files[post.path], contains('Partner’s version'));

      await store.save(mine, original: post, overwrite: true);
      expect(hosts.files[post.path], endsWith('Mine\n'));
    });

    test('can go on after saving, still minding what others do', () async {
      final (store, hosts, _) = await open();
      var post = store.inCategory(.diaries).single;
      for (final text in ['one', 'two']) {
        post = await store.save(post.copyWith(body: text), original: post);
      }
      expect(hosts.files[post.path], endsWith('two\n'));

      hosts.push({
        post.path: '${hosts.files[post.path]}\nPartner’s addition\n',
      });
      await expectLater(
        store.save(post.copyWith(body: 'three'), original: post),
        throwsA(isA<StaleContent>()),
      );
      expect(hosts.files[post.path], contains('Partner’s addition'));
    });

    test('notices when it started from an outdated mirror', () async {
      // The listing comes from GitHub, as the mirror fails to provide it, but
      // the text still comes from the mirror, which has yet to catch up.
      const path = 'data/posts/a.md';
      final hosts = FakeHosts({path: '---\ntitle: a\n---\n\nNew'})
        ..mirror = {path: '---\ntitle: a\n---\n\nOld'};
      hosts.intercept = (request) =>
          request.url.path.endsWith('contents/data/posts') &&
              request.url.host == 'gitee.com'
          ? http.Response('', 502)
          : null;
      final store = PostStore(
        await openRepository(
          hosts,
          settings: {
            ...githubSettings,
            ...giteeSettings,
            'data_source': 'gitee',
          },
        ),
      );
      await store.load();
      final post = store.items.single;
      expect(post.body, 'Old');
      await expectLater(
        store.save(post.copyWith(body: 'Old, edited'), original: post),
        throwsA(isA<StaleContent>()),
      );
      expect(hosts.files[path], contains('New'));
    });

    test('brings back images that were deleted in the meantime', () async {
      final (store, hosts, repo) = await open({
        ...files,
        'images/posts/1.jpg': onePixelPng,
      });
      await repo.imageFile('images/posts/1.jpg'); // seen, and so in the cache
      final post = store.inCategory(.diaries).single;
      hosts.push({post.path: 'Partner’s version', 'images/posts/1.jpg': null});
      await store.save(
        post.copyWith(body: '${post.body}!'),
        original: post,
        overwrite: true,
      );
      expect(hosts.bytesOf('images/posts/1.jpg'), onePixelPng);
    });
  });

  group('images are kept', () {
    /// Saves the only diary without its pictures, after [others] were pushed.
    Future<Iterable<String>> imagesLeft(Map<String, Object> others) async {
      final (store, hosts, _) = await open();
      final post = store.inCategory(.diaries).single;
      hosts.push(others); // none of which this device has seen
      await store.save(post.copyWith(body: 'Text'), original: post);
      return hosts.files.keys.where((path) => path.startsWith('images/'));
    }

    test('unless nothing uses them any more', () async {
      expect(await imagesLeft({}), ['images/posts/shared.jpg']);
    });

    test('while anything refers to them, in whichever way', () async {
      for (final others in [
        {'data/posts/new.md': '![](/images/posts/1.jpg)'},
        {'data/posts/new.md': '---\ncover: /images/posts/1.jpg\n---\n'},
        {'data/posts/new.md': '[the photo](/images/posts/1.jpg)'},
        {'data/posts/new.md': '![][x]\n\n[x]: /images/posts/1.jpg'},
        {'data/gallery.yml': '- url: /images/posts/1.jpg'},
        {'data/moments.yml': '- image: images/posts/1.jpg'},
      ]) {
        expect(
          await imagesLeft(others),
          contains('images/posts/1.jpg'),
          reason: '$others',
        );
      }
    });

    test('when there are files that cannot be read', () async {
      final left = await imagesLeft({
        'data/posts/gbk.md': [0xD5, 0xD5, 0xC6, 0xAC],
      });
      expect(left, contains('images/posts/1.jpg'));
    });
  });

  group('deleting is refused', () {
    test('when the post has been changed', () async {
      final (store, hosts, _) = await open();
      final post = store.inCategory(.diaries).single;
      hosts.push({post.path: 'Partner’s version'});
      await expectLater(store.delete(post), throwsA(isA<StaleContent>()));
      expect(hosts.files.keys, contains(post.path));
    });

    test('when it goes by another name now', () async {
      final (store, hosts, _) = await open();
      final post = store.inCategory(.diaries).single;
      hosts.push({
        post.path: null,
        'data/posts/Renamed.md': hosts.files[post.path],
      });
      await expectLater(store.delete(post), throwsA(isA<StaleContent>()));
      expect(hosts.files.keys, contains('images/posts/1.jpg'));
    });
  });

  test('deleting takes along the images only it showed', () async {
    final (store, hosts, _) = await open();
    await store.delete(store.inCategory(.diaries).single);
    expect(hosts.files.keys, [
      'data/posts/Letter.md',
      'data/posts/notes.txt',
      'images/posts/shared.jpg',
    ]);
    expect(store.items.single.title, 'Letter');
  });
}
