import 'package:flutter_test/flutter_test.dart';
import 'package:qing_space/features/posts/frontmatter.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('reading', () {
    test('finds text and lists', () {
      final meta = Frontmatter.parse(r'''
title: "say \"hi\""
天气: 晴
inline: [旅行, "a, b"]
block:
  - one
  - two
single: four
none: []
blank:
lines: |
  one
  two
''');
      expect(meta.text('title'), 'say "hi"');
      expect(meta.text('天气'), '晴');
      expect(meta.text('lines'), 'one\ntwo');
      expect(meta.text('inline'), isNull);
      expect(meta.list('inline'), ['旅行', 'a, b']);
      expect(meta.list('block'), ['one', 'two']);
      expect(meta.list('single'), ['four']);
      for (final key in ['none', 'blank', 'missing']) {
        expect(meta.list(key), isEmpty);
        expect(meta.text(key), isNull);
      }
    });

    test('keeps numbers as they were written', () {
      final meta = Frontmatter.parse('a: 007\nb: 3.10\nc: true\nd: [1.0]');
      expect([meta['a'], meta['b'], meta['c']], ['007', '3.10', 'true']);
      expect(meta.list('d'), ['1.0']);
    });

    test('refuses what is not a map, rather than losing it', () {
      for (final source in ['title: a: b', 'just text', '- a', 'a: 1\na: 2']) {
        expect(
          () => Frontmatter.parse(source),
          throwsFormatException,
          reason: source,
        );
      }
      expect(Frontmatter.parse('').keys, isEmpty);
    });
  });

  group('changing', () {
    const source = '''
# a comment
title: Day 1
layout: post   # from somewhere else
gallery:
  - {src: a.jpg}
  - {src: b.jpg}
tags: [a, b]''';

    test('leaves everything else alone', () {
      final meta = Frontmatter.parse(source).merge({
        'tags': ['c'],
        'title': 'Day 2',
      });
      expect(
        '$meta',
        source.replaceFirst('Day 1', 'Day 2').replaceFirst('[a, b]', '[c]'),
      );
    });

    test('to the same value changes nothing at all', () {
      final meta = Frontmatter.parse('id: 1\ntitle: "a"\ntags:\n  - x\n  - 2');
      final same = meta.merge({
        'id': 1,
        'title': 'a',
        'tags': ['x', '2'],
        'missing': '',
      });
      expect(same, meta);
      expect(meta.merge({'title': 'b'}), isNot(meta));
    });

    test('tells apart lists that look the same', () {
      final meta = Frontmatter.parse('tags: ["a, b"]');
      expect(
        '${meta.merge({
          'tags': ['a', 'b'],
        })}',
        'tags: [a, b]',
      );
    });

    test('adds at the end and removes', () {
      final meta = Frontmatter.parse(
        'title: a\nid: 1\ncategory: Letters',
      ).merge({'id': null, 'date': '2025-04-29 08:00:00', 'author': []});
      expect('$meta', 'title: a\ncategory: Letters\ndate: 2025-04-29 08:00:00');
    });

    test('starts out in the order given', () {
      final meta = Frontmatter.empty.merge({
        'title': 'A day: out',
        'id': 5,
        'abstract': null,
        'author': ['Ada', '小满'],
      });
      expect('$meta', 'title: "A day: out"\nid: 5\nauthor: [Ada, 小满]');
    });

    test('writes YAML that reads back the same, here and elsewhere', () {
      for (final text in [
        'plain',
        '日记',
        'Day 1: the sea',
        'ends with colon:',
        'a #hash',
        '#start',
        '- dash',
        '"quoted"',
        "it's",
        r'back\slash',
        'line\nbreak',
        'line\u2028separator',
        '[brackets]',
        '{braces}',
        '@at',
        '*star*',
        '007',
        'null',
        '~',
        'true',
        '😊',
        '2025-04-29 08:00:00',
      ]) {
        final meta = Frontmatter.empty
            .merge({
              'key': text,
              'list': [text, 'x, y'],
            })
            .merge({text: 'as a name'});
        final reread = Frontmatter.parse('$meta');
        expect(reread.text('key'), text);
        expect(reread.list('list'), [text, 'x, y']);
        expect(reread.text(text), 'as a name');

        final yaml = loadYaml('$meta') as Map;
        expect('${yaml['key']}', text);
        expect((yaml['list'] as List).map((item) => '$item'), [text, 'x, y']);
      }
    });
  });
}
