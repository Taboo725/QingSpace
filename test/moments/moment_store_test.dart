import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:qing_space/core/repo/content_repository.dart';
import 'package:qing_space/core/repo/local_image.dart';
import 'package:qing_space/core/repo/repo_config.dart';
import 'package:qing_space/features/moments/moment.dart';
import 'package:qing_space/features/moments/moment_store.dart';

import '../support/fake_hosts.dart';

const file = 'data/moments.yml';

/// The way earlier versions wrote it, plus what someone added by hand.
const existing = '''
# Our moments
-
  date: 2025-04-29 14:02:50
  content: "A day out: \\"the sea\\" #1"
  image: "images/moments/2025.04.29_140250.jpg"
  mood: "😊"
  place: Qingdao   # added by hand
-
  date: 2025-05-01 09:00:00
  content: "No picture"
- a note that is not a moment
''';

Future<(MomentStore, FakeHosts)> open([Map<String, Object>? files]) async {
  final hosts = FakeHosts(
    files ?? {file: existing, 'images/moments/2025.04.29_140250.jpg': 'pixels'},
  );
  return (MomentStore(await openRepository(hosts)), hosts);
}

LocalImage picture([int seed = 1]) =>
    LocalImage(Uint8List.fromList([seed]), 'jpg');

void main() {
  test('reads what earlier versions wrote', () async {
    final (store, _) = await open();
    await store.load();
    expect(store.items, [
      Moment(
        date: DateTime(2025, 4, 29, 14, 2, 50),
        content: 'A day out: "the sea" #1',
        photo: 'images/moments/2025.04.29_140250.jpg',
        mood: '😊',
      ),
      Moment(date: DateTime(2025, 5, 1, 9), content: 'No picture'),
    ]);
  });

  test('starts the file when there is none', () async {
    final (store, hosts) = await open({});
    final moment = Moment(
      date: DateTime(2026, 1, 2, 3, 4, 5),
      content: 'First\nmoment: "hi" 🎉',
      mood: '🎉',
    );
    await store.add(moment);
    expect(store.items, [moment]);

    final reopened = MomentStore(await openRepository(hosts));
    await reopened.load();
    expect(reopened.items, [moment]);
  });

  test('adds an entry without touching the others', () async {
    final (store, hosts) = await open();
    await store.add(Moment(date: DateTime(2026), content: 'New'));
    expect(hosts.files[file], startsWith(existing.trimRight()));
    expect(store.items, hasLength(3));
    expect(hosts.messages.last, 'Add moment');
  });

  test('changes only the fields that differ', () async {
    final (store, hosts) = await open();
    await store.load();
    final old = store.items.first;
    await store.replace(
      old,
      Moment(date: old.date, content: 'Changed', photo: old.photo, mood: null),
    );
    final written = hosts.files[file]!;
    expect(written, contains('# Our moments'));
    expect(written, contains('place: Qingdao   # added by hand'));
    expect(written, contains('date: 2025-04-29 14:02:50\n'));
    expect(written, contains('- a note that is not a moment'));
    expect(written, isNot(contains('😊')));
    expect(store.items.first.content, 'Changed');
    expect(store.items.first.mood, isNull);
  });

  test('uploads a photo in the same commit as the entry', () async {
    final (store, hosts) = await open({});
    await store.add(
      Moment(date: DateTime(2026, 3, 4), content: ''),
      upload: picture(),
    );
    final photo = store.items.single.photo!;
    expect(photo, startsWith('images/moments/2026.03.04_'));
    expect(hosts.bytesOf(photo), [1]);
    expect(hosts.messages, ['start', 'Add moment']);
  });

  test('renames the photo along with the date, whatever its size', () async {
    // Earlier versions downloaded the photo to do this. GitHub answers with an
    // empty file above 1 MB, which is what they then put in its place.
    final (store, hosts) = await open();
    await store.load();
    final old = store.items.first;
    await store.replace(
      old,
      Moment(
        date: DateTime(2024, 12, 31, 8),
        content: old.content,
        photo: old.photo,
        mood: old.mood,
      ),
    );
    expect(store.items.first.photo, 'images/moments/2024.12.31_140250.jpg');
    expect(hosts.files.keys.where((path) => path.startsWith('images')), [
      'images/moments/2024.12.31_140250.jpg',
    ]);
    expect(hosts.files['images/moments/2024.12.31_140250.jpg'], 'pixels');
  });

  test('deletes a photo that was replaced or removed', () async {
    final (store, hosts) = await open();
    await store.load();
    final old = store.items.first;
    await store.replace(
      old,
      Moment(date: old.date, content: old.content, photo: old.photo),
      upload: picture(),
    );
    final replacement = store.items.first;
    expect(hosts.files.keys, isNot(contains(old.photo)));
    expect(hosts.files.keys, contains(replacement.photo));

    await store.replace(
      replacement,
      Moment(date: old.date, content: old.content),
    );
    expect(hosts.files.keys, [file]);
  });

  test('keeps the photo when the same one is picked again', () async {
    final (store, hosts) = await open({});
    final date = DateTime(2026);
    await store.add(
      Moment(date: date, content: 'a'),
      upload: picture(),
    );
    final old = store.items.single;
    await store.replace(
      old,
      Moment(date: date, content: 'b', photo: old.photo),
      upload: picture(),
    );
    expect(hosts.bytesOf(store.items.single.photo!), [1]);
  });

  test('keeps a photo that another entry still shows', () async {
    const shared = '''
- {date: 2025-01-01, content: a, image: images/moments/x.jpg}
- {date: 2025-01-02, content: b, image: images/moments/x.jpg}
''';
    final (store, hosts) = await open({
      file: shared,
      'images/moments/x.jpg': 'pixels',
    });
    await store.load();
    await store.remove(store.items.first);
    expect(hosts.files.keys, contains('images/moments/x.jpg'));
    await store.remove(store.items.first);
    expect(hosts.files.keys, isNot(contains('images/moments/x.jpg')));
    expect(store.items, isEmpty);
  });

  test('tells apart moments from the same minute', () async {
    final (store, _) = await open({});
    final date = DateTime(2026);
    await store.add(Moment(date: date, content: 'one'));
    await store.add(Moment(date: date, content: 'two'));
    await store.remove(store.items.last);
    expect(store.items.single.content, 'one');
  });

  test('builds on what was added elsewhere in the meantime', () async {
    final (store, hosts) = await open();
    await store.load();
    hosts.push({
      file: '$existing-\n  date: 2025-06-01 10:00:00\n  content: "Partner"\n',
    });
    await store.add(Moment(date: DateTime(2026), content: 'Mine'));
    expect(
      store.items.map((moment) => moment.content),
      containsAll(['Partner', 'Mine']),
    );
  });

  test('refuses to change what has changed elsewhere', () async {
    final (store, hosts) = await open();
    await store.load();
    hosts.push({file: existing.replaceFirst('A day out', 'Edited')});
    await expectLater(
      store.remove(store.items.first),
      throwsA(isA<StaleContent>()),
    );
    expect(hosts.messages.last, 'elsewhere');
  });

  test('does not mistake a file GitHub cannot find yet for none', () async {
    // It answers 404 for a commit that has only just reached it.
    final (store, hosts) = await open();
    hosts.intercept = (request) {
      final ref = request.url.queryParameters['ref'];
      return request.url.path.endsWith('contents/$file') && ref != 'main'
          ? http.Response('{"message": "No commit found for the ref"}', 404)
          : null;
    };
    await store.add(Moment(date: DateTime(2026), content: 'New'));
    expect(store.items, hasLength(3));
    expect(hosts.files[file], startsWith(existing.trimRight()));
  });

  test('never overwrites a file it cannot read', () async {
    // Earlier versions took this for an empty list and saved just the new one.
    for (final broken in ['- date: "unclosed\n', 'moments: {}\n']) {
      final (store, hosts) = await open({file: broken});
      await store.load();
      expect(store.error, isA<FormatException>());
      await expectLater(
        store.add(Moment(date: DateTime(2026), content: 'x')),
        throwsA(isA<FormatException>()),
      );
      expect(hosts.files[file], broken);
    }
  });

  group('loading', () {
    test('happens once until asked again', () async {
      final (store, hosts) = await open();
      await Future.wait([store.load(), store.load()]);
      await store.load();
      expect(hosts.requests, hasLength(1));
      await store.refresh();
      expect(hosts.requests, hasLength(2));
    });

    test('reports a failure instead of looking empty', () async {
      final (store, hosts) = await open();
      hosts.isOffline = true;
      await store.load();
      expect(store.error, isNotNull);
      expect(store.isLoading, isFalse);

      hosts.isOffline = false;
      await store.refresh();
      expect(store.error, isNull);
      expect(store.items, hasLength(2));

      hosts.isOffline = true;
      await store.refresh();
      expect(store.error, isNotNull);
      expect(store.items, hasLength(2), reason: 'old content stays on show');
    });

    test('waits for a load that is under way', () async {
      final (store, _) = await open();
      unawaited(store.load());
      await store.load();
      expect(store.items, hasLength(2));
    });

    test('does not undo a write that finished first', () async {
      final (store, _) = await open();
      await store.load();
      final refresh = store.refresh();
      await store.add(Moment(date: DateTime(2026), content: 'New'));
      await refresh;
      expect(store.items.map((moment) => moment.content), contains('New'));
    });

    test('starts over when the repository is changed', () async {
      final hosts = FakeHosts({file: existing});
      final repo = await openRepository(hosts, settings: {});
      final store = MomentStore(repo);
      await store.load();
      expect(store.error, isA<RepoNotConfigured>());

      await repo.configureGitHub(
        const RepoConfig(token: 'gh-token', owner: 'us', name: 'space'),
      );
      await store.refresh();
      expect(store.items, hasLength(2));
    });
  });
}
