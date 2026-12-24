import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qing_space/core/repo/local_image.dart';
import 'package:qing_space/features/posts/editor/inline_image.dart';
import 'package:qing_space/features/posts/editor/markdown_controller.dart';
import 'package:qing_space/features/posts/post_markup.dart';

import '../support/fake_hosts.dart';

/// A controller for [text], in which a `|` marks the caret, or two of them a
/// selection.
MarkdownController at(String text) {
  final parts = text.split('|');
  final controller = MarkdownController(parts.join());
  final start = parts.first.length;
  controller.selection = TextSelection(
    baseOffset: start,
    extentOffset: parts.length == 3 ? start + parts[1].length : start,
  );
  return controller;
}

/// The inverse of [at].
String show(MarkdownController controller) {
  final TextEditingValue(:text, :selection) = controller.value;
  return [
    selection.textBefore(text),
    if (!selection.isCollapsed) selection.textInside(text),
    selection.textAfter(text),
  ].join('|');
}

LocalImage picture() => LocalImage(onePixelPng, 'png');

void main() {
  group('images', () {
    const source =
        'Before\n\n'
        '![海边](/images/posts/1.jpg "title")\n\n'
        '<div align="center"><img src="/assets/2.jpg" width="50%"></div>\n\n'
        'After';

    test('are single characters that turn back into what they were', () {
      final controller = MarkdownController(source);
      expect(controller.text, isNot(contains('.jpg')));
      expect(controller.text.length, lessThan(60));
      expect(controller.toMarkdown(), source);
    });

    test('are recognised when typed or pasted', () {
      final controller = at('a |');
      controller.value = controller.value.replaced(
        const TextRange.collapsed(2),
        '![](x.jpg) b',
      );
      expect(controller.text, hasLength(5));
      expect(controller.selection.baseOffset, 5);
      expect(controller.toMarkdown(), 'a ![](x.jpg) b');
    });

    test('are left alone while the input method is composing', () {
      final controller = MarkdownController('');
      const composing = TextEditingValue(
        text: '![](x.jpg)ni',
        selection: TextSelection.collapsed(offset: 12),
        composing: TextRange(start: 10, end: 12),
      );
      controller.value = composing;
      expect(controller.value, composing);
      controller.value = composing.copyWith(composing: TextRange.empty);
      expect(controller.text, hasLength(3));
    });

    test('do not clash with characters the text already uses', () {
      final controller = MarkdownController('\uE800 ![](x.jpg) \uE801');
      expect(controller.toMarkdown(), '\uE800 ![](x.jpg) \uE801');
    });

    test('are inserted as paragraphs of their own', () {
      for (final (before, after) in [
        ('|', '![](p)\n\n|'),
        ('text|', 'text\n\n![](p)\n\n|'),
        ('one|two', 'one\n\n![](p)\n\n|two'),
        ('one\n|\ntwo', 'one\n\n![](p)\n\n|two'),
        ('one\n\n|\n\ntwo', 'one\n\n![](p)\n\n|two'),
        ('one |two|', 'one two\n\n![](p)\n\n|'),
      ]) {
        final controller = at(before);
        final image = picture();
        controller.insertImages([image]);
        final caret = controller.selection.baseOffset;
        expect(
          controller.toMarkdown({image: 'p'}),
          after.replaceFirst('|', ''),
          reason: before,
        );
        expect(
          controller.text.substring(caret),
          after.split('|').last,
          reason: before,
        );
      }
    });

    test('are inserted several at a time, in order', () {
      final controller = MarkdownController('');
      final images = [picture(), picture()];
      controller.insertImages(images);
      expect(controller.pickedImages, images);
      expect(
        controller.toMarkdown({images[0]: 'a', images[1]: 'b'}),
        '![](a)\n\n![](b)\n\n',
      );
    });

    test('are added after the one that is selected, not in its place', () {
      final controller = MarkdownController('a\n\n![](x.jpg)\n\nb')
        ..selectImage(3);
      final image = picture();
      controller.insertImages([image]);
      expect(
        controller.toMarkdown({image: 'p'}),
        'a\n\n![](x.jpg)\n\n![](p)\n\nb',
      );
    });

    test('take their paragraph along only if they were alone in it', () {
      for (final (before, after) in [
        ('a\n\n![](x)\n\nb', 'a\n\nb'),
        ('![](x)\n\nb', 'b'),
        ('a\n![](x)\n\nb', 'a\n\n\nb'),
        ('Look:![](x)\n\nb', 'Look:\n\nb'),
        ('a\n\n![](x)', 'a\n\n'),
      ]) {
        final controller = MarkdownController(before);
        controller.removeImage(
          controller.text.indexOf(RegExp('[\uE800-\uEFFF]')),
        );
        expect(controller.toMarkdown(), after, reason: before);
      }
    });

    test('go on the clipboard as Markdown, also before they are uploaded', () {
      final controller = MarkdownController('a ![x](/images/posts/1.jpg) b')
        ..selection = const TextSelection(baseOffset: 0, extentOffset: 5);
      expect(controller.selectedMarkdown, 'a ![x](/images/posts/1.jpg) b');

      final image = picture();
      final source = MarkdownController('')..insertImages([image]);
      source.selection = TextSelection(
        baseOffset: 0,
        extentOffset: source.text.length,
      );
      final target = MarkdownController(source.selectedMarkdown);
      expect(target.pickedImages, [image]);
      expect(target.toMarkdown({image: 'p'}), '![](p)\n\n');
    });

    test('are never written out without a place to go', () {
      final controller = MarkdownController('')..insertImages([picture()]);
      expect(controller.toMarkdown, throwsStateError);
    });

    test('can be captioned and removed', () {
      final controller = MarkdownController('a\n\n![](x.jpg)\n\nb');
      controller.replaceImage(3, const InlineImage.stored('x.jpg', alt: '海'));
      expect(controller.toMarkdown(), 'a\n\n![海](x.jpg)\n\nb');
      controller.removeImage(3);
      expect(controller.toMarkdown(), 'a\n\nb');
      expect(controller.pickedImages, isEmpty);
    });

    test('that were deleted are not uploaded', () {
      final controller = MarkdownController('')..insertImages([picture()]);
      controller.text = 'something else';
      expect(controller.pickedImages, isEmpty);
    });
  });

  group('inline formatting', () {
    void check(InlineStyle style, String before, String after) {
      final controller = at(before)..toggleInline(style);
      expect(show(controller), after, reason: '$style on "$before"');
    }

    test('goes on and off', () {
      check(.bold, 'a |b| c', 'a **|b|** c');
      check(.bold, 'a **|b|** c', 'a |b| c');
      check(.italic, 'a |b| c', 'a *|b|* c');
      check(.italic, 'a *|b|* c', 'a |b| c');
      check(.strikethrough, '|b|', '~~|b|~~');
    });

    test('tells bold from italic', () {
      check(.italic, '**|b|**', '***|b|***');
      check(.italic, '***|b|***', '**|b|**');
      check(.bold, '***|b|***', '*|b|*');
      check(.bold, '*|b|*', '***|b|***');
    });

    test('is ready to be typed into without a selection', () {
      check(.bold, 'a |', 'a **|**');
      check(.bold, 'a **|**', 'a |');
    });

    test('covers every line of a selection', () {
      check(.bold, '|a\n\nb|', '|**a**\n\n**b**|');
    });

    test('leaves out spaces and marks at the ends of a selection', () {
      check(.bold, 'a| b |c', 'a **|b|** c');
      check(.bold, 'a |**b**| c', 'a |b| c');
      check(.italic, '|**b**|', '*|**b**|*');
    });
  });

  group('block formatting', () {
    void check(BlockStyle style, String before, String after) {
      final controller = at(before)..toggleBlock(style);
      expect(show(controller), after, reason: '$style on "$before"');
    }

    test('goes on and off for the line with the caret', () {
      check(.heading, 'a\nb|c\nd', 'a\n## b|c\nd');
      check(.heading, 'a\n## b|c\nd', 'a\nb|c\nd');
      check(.quote, '|', '> |');
      check(.bullets, 'a|', '- a|');
    });

    test('replaces the style that is there', () {
      check(.quote, '## a|', '> a|');
      check(.bullets, '1. a|', '- a|');
    });

    test('covers every line of a selection', () {
      check(.numbers, '|a\n\nb|', '|1. a\n\n2. b|');
      check(.numbers, '|1. a\n\n2. b|', '|a\n\nb|');
      check(.bullets, '|- a\nb|', '|- a\n- b|');
    });
  });
}
