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
      expect(post.category, isNull);
    });

    test('has a date if it is given one', () {
      Post dated(String date) => parse('---\ndate: $date\n---\n');
      expect(dated('2025-04-29 10:30:00').date, DateTime(2025, 4, 29, 10, 30));
      expect(dated('2025-04-29').date, DateTime(2025, 4, 29));
      expect(dated('someday').date, isNull);
    });

    test('is in the category its frontmatter names', () {
      expect(
        parse('---\ncategory: Diaries\n---\n').category,
        PostCategory.diaries,
      );
      expect(
        parse('---\ncategory: letters\n---\n').category,
        PostCategory.diaries,
        reason: 'misspelled, it has to turn up somewhere',
      );
      // Mentioning one in the text is not the same thing.
      expect(parse('---\ntitle: a\n---\n').category, isNull);
      expect(parse('Text\n\ncategory: Letters').category, isNull);
    });

    test('knows which fields it has no control for', () {
      final post = parse('---\ntitle: a\nweather: 晴\ncc: [x, y]\n---\n');
      expect(post.customFields, ['weather', 'cc']);
      expect(Post.isCustomField('weather'), isTrue);
      expect(Post.isCustomField('tags'), isFalse);
    });

    test('keeps the indentation of the first paragraph', () {
      const body = '　　春天来了。\n\n　　花也开了。';
      expect(parse('---\ntitle: a\n---\n\n$body\n').body, body);
    });

    test('round-trips', () {
      const source =
          '---\ntitle: "a: b"\ncc:\n  - x\n---\n\nText\n\n![](/images/posts/1.jpg)\n';
      expect(parse(source).toMarkdown(), source);
    });

    test('names its file after the title, safely', () {
      final post = parse('---\ntitle: "Why? a/b: <c>"\n---\n');
      expect(post.fileName, 'Why ab c');
      expect(parse('---\ntitle: "???"\n---\n').fileName, 'untitled');
    });
  });

  group('images', () {
    test('are found in the text', () {
      final image = ImageMarkup.allIn(
        'before ![海 边](/images/posts/1.jpg) after',
      ).single;
      expect(image.alt, '海 边');
      expect(image.reference, '/images/posts/1.jpg');
      expect(image.path, 'images/posts/1.jpg');
      expect(ImageMarkup.allIn('![](a.jpg) ![](b.jpg)\n![](c.jpg)').length, 3);
      for (final other in ['![]()', '[a](b.jpg)', '![a](b\nc)', '![a](b c)']) {
        expect(ImageMarkup.allIn(other), isEmpty, reason: other);
      }
    });

    test('are addressed the way they are on the web', () {
      for (final (reference, path) in [
        ('/images/posts/1.jpg', 'images/posts/1.jpg'),
        ('images/posts/1.jpg', 'images/posts/1.jpg'),
        ('/images/posts/a%20b.jpg', 'images/posts/a b.jpg'),
        ('https://x.com/a%20b.jpg', 'https://x.com/a%20b.jpg'),
        // Not encoded at all, or in some other way.
        ('/images/posts/50%.jpg', 'images/posts/50%.jpg'),
        ('/images/posts/%D5%D5.jpg', 'images/posts/%D5%D5.jpg'),
      ]) {
        expect(ImageMarkup.pathOf(reference), path);
      }
    });

    test('get a paragraph of their own if they have a line to themselves', () {
      const image = '![x](/images/posts/1.jpg)';
      expect(separateImages('a\n$image\nb'), 'a\n\n$image\n\nb');
      expect(separateImages('a $image b'), 'a $image b');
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
