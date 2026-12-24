import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/repo/local_image.dart';
import '../post_markup.dart';
import '../post_typography.dart';
import 'inline_image.dart';
import 'live_markdown.dart';

/// Ways to style whole lines, by the mark each line starts with.
enum BlockStyle {
  heading('## '),
  quote('> '),
  bullets('- '),
  numbers('1. ');

  const BlockStyle(this.mark);

  final String mark;

  bool matches(String line) => switch (this) {
    numbers => RegExp(r'^\d+[.)] ').hasMatch(line),
    _ => line.startsWith(mark),
  };

  static final _anyMark = RegExp(r'^(?:#{1,6}|>|[-*+]|\d+[.)])[ \t]+');
}

/// Edits Markdown in a plain [TextField] that shows it as it will be read.
///
/// The document is one string, which leaves selection, undo, the clipboard and
/// input methods to work as they do in any other text field. Pictures are part
/// of that string: each is a single character from Unicode's private use area,
/// drawn as the picture itself and turned back into Markdown by [toMarkdown].
class MarkdownController extends TextEditingController {
  MarkdownController(String markdown) {
    text = markdown;
  }

  static const _firstPlaceholder = 0xE800;
  static final _placeholder = RegExp('[\uE800-\uEFFF]');

  /// Every picture that has been in the document, by its character. None are
  /// dropped, because undo or a paste can bring them back.
  final _images = <String, InlineImage>{};

  /// Builds the picture at [offset] in the text.
  Widget Function(InlineImage image, int offset, {required bool isSelected})?
  imageBuilder;

  /// Whether to show the syntax on the line that is being edited.
  bool get isEditing => _isEditing;
  bool _isEditing = false;
  set isEditing(bool value) {
    if (value == _isEditing) return;
    _isEditing = value;
    notifyListeners();
  }

  /// The pictures currently in the document that have yet to be uploaded.
  List<LocalImage> get pickedImages => [
    for (final match in _placeholder.allMatches(text))
      ?_images[match[0]]?.picked,
  ];

  /// The document as Markdown, given where the [pickedImages] are uploaded to.
  String toMarkdown([Map<LocalImage, String> paths = const {}]) =>
      _expand(text, (image) => image.toMarkdown(paths[image.picked]));

  /// The selected text as it should go on the clipboard.
  ///
  /// The characters that stand for pictures mean nothing outside this very
  /// document, so there they are written out.
  String get selectedMarkdown =>
      _expand(_selectedRange.textInside(text), (image) => image.toClipboard());

  String _expand(String text, String Function(InlineImage image) write) =>
      text.replaceAllMapped(_placeholder, (match) {
        final image = _images[match[0]];
        return image == null ? match[0]! : write(image);
      });

  // ── Text ──────────────────────────────────────────────────────────────────

  /// Replaces image markup with the image, wherever it came from: a document
  /// being opened, a paste, or somebody typing it out.
  @override
  set value(TextEditingValue newValue) {
    var next = newValue;
    // Leave text alone that the input method is still working on.
    if (!next.composing.isValid || next.composing.isCollapsed) {
      for (final markup in ImageMarkup.allIn(next.text).toList().reversed) {
        next = next.replaced(
          TextRange(start: markup.start, end: markup.end),
          _characterFor(InlineImage.fromMarkup(markup), next.text),
        );
      }
    }
    super.value = next;
  }

  /// Picks a character to stand for [image] that [document] does not use.
  String _characterFor(InlineImage image, String document) {
    var code = _firstPlaceholder + _images.length;
    String character;
    do {
      character = String.fromCharCode(code++);
    } while (_images.containsKey(character) || document.contains(character));
    _images[character] = image;
    return character;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final live = LiveMarkdown(
      text,
      PostTypography.of(context),
      editing: _isEditing ? selection : TextRange.empty,
    );
    for (final match in _placeholder.allMatches(text)) {
      final image = _images[match[0]];
      if (image == null) continue;
      final isSelected =
          selection.start <= match.start && selection.end >= match.end;
      if (imageBuilder?.call(image, match.start, isSelected: isSelected)
          case final widget?) {
        live.embed(match.start, widget);
      }
    }
    if (withComposing && value.isComposingRangeValid) {
      live.paint(
        value.composing,
        const TextStyle(decoration: TextDecoration.underline),
      );
    }
    return TextSpan(style: style, children: live.build());
  }

  // ── Images ────────────────────────────────────────────────────────────────

  /// Adds [images] at the caret, each in a paragraph of its own.
  ///
  /// Whatever is selected stays: most often that is the picture added last.
  void insertImages(Iterable<LocalImage> images) {
    if (images.isEmpty) return;
    final offset = _selectedRange.end;
    final before = text.substring(0, offset);
    final after = text.substring(offset);
    final paragraphs = [
      for (final image in images) _characterFor(.picked(image), text),
    ].join('\n\n');

    final lead = switch (before) {
      '' => '',
      _ when before.endsWith('\n\n') => '',
      _ when before.endsWith('\n') => '\n',
      _ => '\n\n',
    };
    final trail = switch (after) {
      _ when after.startsWith('\n\n') => '',
      _ when after.startsWith('\n') => '\n',
      _ => '\n\n',
    };
    final end = before.length + lead.length + paragraphs.length;
    value = TextEditingValue(
      text: '$before$lead$paragraphs$trail$after',
      // At the start of the next paragraph, ready to write on.
      selection: .collapsed(offset: end + 2),
    );
  }

  /// Selects the picture at [offset].
  void selectImage(int offset) =>
      selection = TextSelection(baseOffset: offset, extentOffset: offset + 1);

  void replaceImage(int offset, InlineImage image) => value = value.replaced(
    TextRange(start: offset, end: offset + 1),
    _characterFor(image, text),
  );

  /// Removes the picture at [offset], and with it the paragraph if it was the
  /// only thing in there.
  void removeImage(int offset) {
    final before = text.substring(0, offset);
    final isParagraph =
        (before.isEmpty || before.endsWith('\n\n')) &&
        text.startsWith('\n\n', offset + 1);
    value = TextEditingValue(
      text: text.replaceRange(offset, offset + (isParagraph ? 3 : 1), ''),
      selection: .collapsed(offset: offset),
    );
  }

  // ── Formatting ────────────────────────────────────────────────────────────

  /// The selection, or the end of the document if it was never focused.
  TextRange get _selectedRange => selection.isValid
      ? TextRange(start: selection.start, end: selection.end)
      : TextRange.collapsed(text.length);

  /// Puts [style] on the selected text, or takes it off again.
  void toggleInline(InlineStyle style) {
    final mark = style.mark;
    final range = _contentOf(_selectedRange, style);
    final before = range.textBefore(text);
    final after = range.textAfter(text);
    final inside = range.textInside(text);

    if (_isStyled(before, after, style)) {
      value = TextEditingValue(
        text:
            before.substring(0, before.length - mark.length) +
            inside +
            after.substring(mark.length),
        selection: TextSelection(
          baseOffset: range.start - mark.length,
          extentOffset: range.end - mark.length,
        ),
      );
      return;
    }
    // Marks do not reach across lines, so each line gets its own.
    final isMultiline = inside.contains('\n');
    final styled = [
      for (final line in inside.split('\n'))
        isMultiline && line.trim().isEmpty ? line : '$mark$line$mark',
    ].join('\n');
    final margin = isMultiline ? 0 : mark.length;
    value = TextEditingValue(
      text: '$before$styled$after',
      selection: TextSelection(
        baseOffset: range.start + margin,
        extentOffset: range.start + styled.length - margin,
      ),
    );
  }

  /// [range] without what does not belong between marks: spaces at either end,
  /// and marks of [style] that were selected along with the text.
  TextRange _contentOf(TextRange range, InlineStyle style) {
    final inside = range.textInside(text);
    if (inside.trim().isEmpty) return range;
    final start = range.start + inside.length - inside.trimLeft().length;
    final content = inside.trim();
    final isMarked =
        style.pattern.matchAsPrefix(content)?.end == content.length;
    final margin = isMarked ? style.mark.length : 0;
    return TextRange(
      start: start + margin,
      end: start + content.length - margin,
    );
  }

  /// Whether the marks between [before] and [after] include those of [style]:
  /// `***` is both bold and italic, `**` only bold.
  static bool _isStyled(String before, String after, InlineStyle style) {
    final mark = RegExp.escape(style.mark[0]);
    final opening = RegExp('$mark*\$').firstMatch(before)![0]!.length;
    final closing = RegExp('^$mark*').firstMatch(after)![0]!.length;
    final marks = min(opening, closing);
    return style.mark.length == 1 ? marks.isOdd : marks >= style.mark.length;
  }

  /// Turns every line the selection touches into [style], or back into plain
  /// paragraphs if they all have it already.
  void toggleBlock(BlockStyle style) {
    final range = _selectedRange;
    final start = range.start == 0
        ? 0
        : text.lastIndexOf('\n', range.start - 1) + 1;
    final nextBreak = text.indexOf('\n', range.end);
    final end = nextBreak < 0 ? text.length : nextBreak;
    final lines = text.substring(start, end).split('\n');

    final written = lines.where((line) => line.trim().isNotEmpty);
    final isOn = written.isNotEmpty && written.every(style.matches);
    var number = 0;
    final styled = lines
        .map((line) {
          final plain = line.replaceFirst(BlockStyle._anyMark, '');
          if (isOn) return plain;
          if (plain.isEmpty && lines.length > 1) return plain;
          return style == .numbers
              ? '${++number}. $plain'
              : '${style.mark}$plain';
        })
        .join('\n');

    value = TextEditingValue(
      text: text.replaceRange(start, end, styled),
      selection: range.isCollapsed
          ? TextSelection.collapsed(
              offset: (range.end + styled.length - (end - start)).clamp(
                start,
                start + styled.length,
              ),
            )
          : TextSelection(
              baseOffset: start,
              extentOffset: start + styled.length,
            ),
    );
  }
}
