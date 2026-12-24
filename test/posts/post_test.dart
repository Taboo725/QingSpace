import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:qing_space/features/posts/post.dart';
import 'package:qing_space/features/posts/post_markup.dart';

Post parse(String source, [String name = 'a.md']) =>
    Post.parse(source, path: 'data/posts/$name');

void main() {
  group('Post', () {
    test('splits frontmatter from text', () {
      final post = parse('---\r\ntitle: Hello\r\n---\r\n\r\nBody\r\n');
      expect(post.title, 'Hello');
      expect(post.body, 'Body');
    });

    test('does not need frontmatter', () {
      final post = parse('Just text\n\n---\n\nmore\n\n---\n\nend', 'Note.md');
      expect(post.title, 'Note');
      expect(post.body, 'Just text\n\n---\n\nmore\n\n---\n\nend');
      expect(post.categories, isEmpty);
    });

    test('takes date and title from the file name if it has to', () {
      final post = parse('Body', '2025-04-29-Spring Trip.md');
      expect(post.date, DateTime(2025, 4, 29));
      expect(post.title, 'Spring Trip');
    });

    test('goes by its frontmatter first', () {
      final post = parse(
        '---\ntitle: Better\ndate: 2025-05-01 8:5:0\n---\n\nBody',
        '2025-04-29-slug.md',
      );
      expect(post.title, 'Better');
      expect(post.date, DateTime(2025, 5, 1, 8, 5));
    });

    test('reads dates however they were written', () {
      for (final (text, expected) in [
        ('2025-04-29T10:30:00.000', DateTime(2025, 4, 29, 10, 30)),
        ('2025-04-29 0:0:00', DateTime(2025, 4, 29)),
        ('2025-4-9', DateTime(2025, 4, 9)),
        ('written 2025-4-9 at dawn', DateTime(2025, 4, 9)),
        ('someday', null),
      ]) {
        expect(parse('---\ndate: $text\n---\n').date, expected, reason: text);
      }
    });

    test('ignores an abstract that is only punctuation', () {
      expect(parse('---\nabstract: Short\n---\n').abstract, 'Short');
      expect(parse('---\nabstract: ---\n---\n').abstract, isNull);
      expect(parse('---\nabstract: ...\n---\n').abstract, isNull);
    });

    test('finds its category under either key, in any case', () {
      expect(parse('---\ncategory: Diaries\n---\n').isIn(.diaries), isTrue);
      final both = parse('---\ncategories: [diaries, LETTERS]\n---\n');
      expect(both.isIn(.diaries) && both.isIn(.letters), isTrue);
      // Mentioning one in the text is not the same thing.
      final text = parse('---\ncategory: Diaries\n---\n\ncategory: letters');
      expect(text.isIn(.letters), isFalse);
    });

    test('moves to another category without touching those of the user', () {
      String move(String meta) =>
          '${parse('---\n$meta\n---\n').movedTo(.letters).meta}';
      expect(move('category: Diaries'), 'category: Letters');
      expect(move('title: a'), 'title: a\ncategory: Letters');
      expect(move('categories: [diaries]'), 'category: Letters');
      expect(
        move('categories: [Diaries, 旅行, 美食]'),
        'categories: [Letters, 旅行, 美食]',
      );
      expect(move('category: 旅行'), 'categories: [Letters, 旅行]');
    });

    test('knows which fields it has no control for', () {
      final post = parse('---\ntitle: a\nweather: 晴\ncc: [x, y]\n---\n');
      expect(post.customFields, ['weather', 'cc']);
    });

    test('lets the user add fields that cannot do any harm', () {
      for (final name in ['weather', '天气', 'with space', 'a-b']) {
        expect(Post.isValidField(name), isTrue, reason: name);
      }
      for (final name in [
        '', ' x', 'tags', 'Date', 'id', '-x', '#x', 'a: b', 'a:', '@x', '[x]',
        '"x', 'a #b', 'a\nb', //
      ]) {
        expect(Post.isValidField(name), isFalse, reason: name);
      }
    });

    test('keeps the indentation of the first paragraph', () {
      const body = '　　春天来了。\n\n　　花也开了。';
      expect(parse('---\ntitle: a\n---\n\n$body\n').body, body);
    });

    test('round-trips', () {
      const source =
          '---\ntitle: a: b\ncc:\n  - x\n---\n\nText\n\n![](/images/posts/1.jpg)\n';
      expect(parse(source).toMarkdown(), source);
    });

    test('names its file after the title, safely', () {
      final post = parse('---\ntitle: "Why? a/b: <c>"\n---\n');
      expect(post.fileName, 'Why ab c');
      expect(parse('---\ntitle: "???"\n---\n').fileName, 'untitled');
      expect(
        parse(
          '---\ntitle: New\ndate: 2025-05-01\n---\n',
          '2025-04-29-old.md',
        ).fileName,
        '2025-05-01-New',
      );
    });
  });

  group('images', () {
    test('resolve to where they are kept today', () {
      for (final reference in [
        '/images/posts/a b.jpg',
        'images/posts/a b.jpg',
        '/images/posts/a%20b.jpg',
        'source/assets/a b.jpg',
        '/assets/2025/a b.jpg',
        'a b.jpg',
        './a b.jpg',
      ]) {
        expect(resolveImage(reference), 'images/posts/a b.jpg');
      }
      expect(resolveImage('/images/gallery/a.jpg'), 'images/gallery/a.jpg');
      expect(resolveImage('/photos/a.jpg'), 'photos/a.jpg');
      // "照片", percent-encoded in GBK; and a percent sign that is just that.
      for (final name in ['%D5%D5%C6%AC.jpg', '50%de.jpg']) {
        expect(resolveImage('/images/posts/$name'), 'images/posts/$name');
      }
      expect(
        resolveImage('https://x.com/a%20b.jpg'),
        'https://x.com/a%20b.jpg',
      );
      expect(resolveImage('/images/posts/50%.jpg'), 'images/posts/50%.jpg');
    });

    test('are found in Markdown and HTML', () {
      for (final (markup, alt, reference) in [
        ('![](1.jpg)', '', '1.jpg'),
        ('![海 边](/images/posts/1.jpg)', '海 边', '/images/posts/1.jpg'),
        ('![x](</images/posts/1 2.jpg> "t")', 'x', '/images/posts/1 2.jpg'),
        ("![x](1.jpg 'title')", 'x', '1.jpg'),
        ('![x]( 1.jpg  "a (b)" )', 'x', '1.jpg'),
        ('![](my photo.jpg)', '', 'my photo.jpg'),
        ('![](a (1).jpg)', '', 'a (1).jpg'),
        ('![a [1]](1.jpg)', 'a [1]', '1.jpg'),
        ('<img width="9" src="/a b.jpg" alt="">', '', '/a b.jpg'),
        ("<IMG SRC='1.jpg'/>", '', '1.jpg'),
        ('<img src=1.jpg>', '', '1.jpg'),
      ]) {
        final image = ImageMarkup.allIn('before $markup after').single;
        expect(image.source, markup);
        expect(image.alt, alt, reason: markup);
        expect(image.reference, reference, reason: markup);
      }
      expect(ImageMarkup.allIn('![](a.jpg) ![](b.jpg)\n![](c.jpg)').length, 3);
      for (final other in [
        '![]()',
        '[a](b.jpg)',
        '![a](b\nc)',
        '<img alt="x">',
      ]) {
        expect(ImageMarkup.allIn(other), isEmpty, reason: other);
      }
    });

    test('are written so that they can be rendered', () {
      expect(
        normalise('a\n![x](/images/posts/1.jpg)\nb'),
        'a\n\n![x](<images/posts/1.jpg>)\n\nb',
        reason: 'with a paragraph of its own if it had a line to itself',
      );
      expect(
        normalise('a ![](海 #1 (a).jpg "t") b'),
        'a ![](<images/posts/%E6%B5%B7%20%231%20(a).jpg>) b',
      );
      expect(
        normalise('<div align="center">\n<img src="1.jpg"/>\n</div>').trim(),
        '![](<images/posts/1.jpg>)',
      );
      expect(
        normalise('![](https://x.com/a%20b.jpg?c=d#e)').trim(),
        '![](<https://x.com/a%20b.jpg?c=d#e>)',
      );
    });

    test('are mentioned in more ways than one', () {
      const path = 'images/posts/海 1.jpg';
      for (final text in [
        '![](/images/posts/海 1.jpg)',
        'cover: /images/posts/海 1.jpg',
        '[here](%E6%B5%B7%201.jpg)',
        '[1]: <海 1.jpg>',
      ]) {
        expect(mentions(text, path), isTrue, reason: text);
      }
      expect(mentions('![](/images/posts/海 2.jpg)', path), isFalse);
    });
  });

  group('words', () {
    test('are counted per character in Chinese, per word elsewhere', () {
      expect(countWords('今天，去了海边。'), 6);
      expect(countWords('We went to the sea, 3 times!'), 7);
      expect(countWords('和 Alice 去 KTV'), 4);
      expect(countWords(''), 0);
    });

    test('do not include syntax and images', () {
      expect(
        countWords(
          '## 标题\n\n**重点** 和 [链接](https://a.b/c)\n\n'
          '![说明](/images/posts/a.jpg)\n\n- 项目\n\n---\n',
        ),
        9,
      );
    });
  });

  group('inline styles', () {
    String render(String source) =>
        md.markdownToHtml(source, inlineSyntaxes: inlineStyleSyntaxes).trim();

    test('work next to Chinese punctuation', () {
      expect(
        render('**“你好”**她说，**注意：**小心'),
        '<p><strong>“你好”</strong>她说，<strong>注意：</strong>小心</p>',
      );
    });

    test('nest', () {
      expect(
        render('**a *b* c** ***d*** ~~e~~'),
        '<p><strong>a <em>b</em> c</strong> '
        '<strong><em>d</em></strong> <del>e</del></p>',
      );
    });

    test('leave lone marks alone', () {
      expect(render('2 * 3 * 4 = 24'), '<p>2 * 3 * 4 = 24</p>');
      expect(render('a ** b'), '<p>a ** b</p>');
    });
  });
}
