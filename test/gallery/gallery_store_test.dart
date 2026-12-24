import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:qing_space/core/repo/local_image.dart';
import 'package:qing_space/features/gallery/gallery_photo.dart';
import 'package:qing_space/features/gallery/gallery_store.dart';

import '../support/fake_hosts.dart';

const file = 'data/gallery.yml';
const existing = '''
-
  url: "/images/gallery/IMG_1.jpg"
  caption: "Spring"
  date: 2025-04-29

-
  url: "https://example.com/a.jpg"
  caption: "No date"

''';

Future<(GalleryStore, FakeHosts)> open() async {
  final hosts = FakeHosts({file: existing, 'images/gallery/IMG_1.jpg': 'one'});
  final store = GalleryStore(await openRepository(hosts));
  await store.load();
  return (store, hosts);
}

void main() {
  test('reads what earlier versions wrote', () async {
    final (store, _) = await open();
    expect(store.items, [
      GalleryPhoto(
        photo: 'images/gallery/IMG_1.jpg',
        caption: 'Spring',
        date: DateTime(2025, 4, 29),
      ),
      const GalleryPhoto(
        photo: 'https://example.com/a.jpg',
        caption: 'No date',
      ),
    ]);
  });

  test('puts new photos first, under a name of their own', () async {
    final (store, hosts) = await open();
    for (final seed in [1, 2]) {
      await store.add(
        GalleryPhoto(photo: '', caption: '$seed', date: DateTime(2026, 1, 2)),
        upload: LocalImage(Uint8List.fromList([seed]), 'jpg'),
      );
    }
    expect(store.items.map((photo) => photo.caption), [
      '2',
      '1',
      'Spring',
      'No date',
    ]);
    expect(hosts.files[file], startsWith('- url: /images/gallery/2026.01.02_'));
    expect(hosts.bytesOf(store.items[0].photo), [2]);
    expect(hosts.bytesOf(store.items[1].photo), [1]);
  });

  test('editing a caption keeps the date and the photo', () async {
    final (store, hosts) = await open();
    final old = store.items.first;
    await store.replace(
      old,
      GalleryPhoto(photo: old.photo, caption: 'Summer', date: old.date),
    );
    expect(hosts.files[file], existing.replaceFirst('"Spring"', 'Summer'));
    expect(hosts.files.keys, contains('images/gallery/IMG_1.jpg'));
  });

  test('deleting takes the photo along, but not one from the web', () async {
    final (store, hosts) = await open();
    await store.remove(store.items.last);
    expect(store.items, hasLength(1));
    await store.remove(store.items.single);
    expect(hosts.files.keys, [file]);
    expect(store.items, isEmpty);
  });
}
