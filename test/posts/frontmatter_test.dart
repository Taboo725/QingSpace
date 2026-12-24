import 'package:flutter_test/flutter_test.dart';
import 'package:qing_space/features/posts/frontmatter.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('reading', () {
    test('values that YAML proper would choke on', () {
      // Earlier versions wrote titles without quoting them.
      final meta = Frontmatter.parse('''
title: Day 1: the "sea" #1
mood: @home
half: "open
link: https://example.com/a?b=c#d
''');
      expect(meta['title'], 'Day 1: the "sea" #1');
      expect(meta['mood'], '@home');
      expect(meta['half'], '"open');
      expect(meta['link'], 'https://example.com/a?b=c#d');
    });

    test('quoted values, escapes and all', () {
      final meta = Frontmatter.parse(r'''
a: "say \"hi\"\nthen go"
b: 'it''s'
c: "one" and "two"
''');
      expect(meta['a'], 'say "hi"\nthen go');
      expect(meta['b'], "it's");
      expect(meta['c'], '"one" and "two"');
    });

    test('lists in every notation', () {
      final meta = Frontmatter.parse('''
inline: [旅行, "a, b", 'c']
block:
- one
- two
indented:
  - three
single: four
none: []
blank:
''');
      expect(meta.list('inline'), ['旅行', 'a, b', 'c']);
      expect(meta.list('block'), ['one', 'two']);
      expect(meta.list('indented'), ['three']);
      expect(meta.list('single'), ['four']);
      expect(meta.list('none'), isEmpty);
      expect(meta.list('blank'), isEmpty);
      expect(meta.list('missing'), isEmpty);
    });

    test('lists written by earlier versions, quotes and all', () {
      final meta = Frontmatter.parse('tags: ["你好"她说, b]');
      expect(meta.list('tags'), ['"你好"她说', 'b']);
    });

    test('lines with separators that are not line breaks', () {
      final meta = Frontmatter.parse('abstract: one\u2028two\nid: 1');
      expect(meta.text('abstract'), 'one\u2028two');
      expect('${meta.merge({'abstract': 'x'})}', 'abstract: x\nid: 1');
    });

    test('text that spans lines', () {
      final meta = Frontmatter.parse('abstract: |\n  one\n  two\nid: 3');
      expect(meta.text('abstract'), 'one\ntwo');
      expect(meta.text('id'), '3');
    });

    test('keys in any language and case', () {
      final meta = Frontmatter.parse('天气: 晴\nTitle: Hi\nwith space: yes');
      expect(meta.keys, ['天气', 'Title', 'with space']);
      expect(meta['天气'], '晴');
      expect(meta['title'], 'Hi');
    });

    test('Windows line endings', () {
      expect(Frontmatter.parse('a: 1\r\nb: 2').text('a'), '1');
    });

    test('keeps numbers as they were written', () {
      final meta = Frontmatter.parse('a: 007\nb: 3.10\nc: true');
      expect([meta['a'], meta['b'], meta['c']], ['007', '3.10', 'true']);
    });
  });

  group('changing', () {
    const source = '''
# a comment
title: Day 1: the sea #1
layout: post   # from the old blog
gallery:
  - {src: a.jpg}
  - {src: b.jpg}
tags: [a, b]''';

    test('leaves every other line alone', () {
      final meta = Frontmatter.parse(source).merge({
        'tags': ['c'],
        'title': 'Day 2',
      });
      expect(
        '$meta',
        source
            .replaceFirst('Day 1: the sea #1', 'Day 2')
            .replaceFirst('[a, b]', '[c]'),
      );
    });

    test('to the same value changes nothing at all', () {
      final meta = Frontmatter.parse(source);
      expect(
        meta.merge({
          'title': 'Day 1: the sea #1',
          'tags': ['a', 'b'],
        }),
        meta,
      );
    });

    test('adds, removes, and keeps the spelling of keys', () {
      final meta = Frontmatter.parse(
        'Title: a\nid: 1',
      ).merge({'title': 'b', 'id': null, 'date': '2025-04-29 08:00:00'});
      expect('$meta', 'Title: b\ndate: 2025-04-29 08:00:00');
      expect('${meta.merge({'title': '', 'date': []})}', '');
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
        final meta = Frontmatter.empty.merge({
          'key': text,
          'list': [text, 'x, y'],
        });
        final reread = Frontmatter.parse('$meta');
        expect(reread.text('key'), text);
        expect(reread.list('list'), [text, 'x, y']);

        final yaml = loadYaml('$meta') as Map;
        expect('${yaml['key']}', text);
        expect((yaml['list'] as List).map((item) => '$item'), [text, 'x, y']);
      }
    });
  });
}
