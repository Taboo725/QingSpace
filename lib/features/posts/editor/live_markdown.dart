import 'package:flutter/material.dart';

import '../post_markup.dart';
import '../post_typography.dart';

final _heading = RegExp(r'^(#{1,6})[ \t]+');
final _quote = RegExp(r'^[ \t]*(?:>[ \t]?)+');
final _rule = RegExp(r'^(?:-{3,}|\*{3,}|_{3,})[ \t]*$');
final _fence = RegExp(r'^[ \t]*(?:```|~~~)');
final _code = RegExp(r'`[^`\n]+`');
final _link = RegExp(r'\[([^\]\n]+)\]\([^)\n]*\)');
final _tag = RegExp(r'</?[a-zA-Z][^>\n]*>');

/// Matches the bullet or number that starts a list item.
final listMarker = RegExp(r'^[ \t]*(?:[-*+]|(\d+)([.)]))[ \t]+');

/// Styles Markdown source the way it will look once rendered.
///
/// The characters themselves are never changed or left out: selections and
/// input methods address them by position. Syntax that is absent from the end
/// result is made invisibly small instead, except on the lines being edited.
class LiveMarkdown {
  LiveMarkdown(this.text, this._type, {TextRange editing = TextRange.empty})
    : _styles = List.filled(text.length, null) {
    var start = 0;
    var isCode = false;
    for (final line in text.split('\n')) {
      final end = start + line.length;
      final isFence = _fence.hasMatch(line);
      if (isCode || isFence) {
        paint(TextRange(start: start, end: end), _type.code);
      } else {
        final isEditing =
            editing.isValid && editing.start <= end && editing.end >= start;
        _styleLine(line, start, isEditing);
      }
      if (isFence) isCode = !isCode;
      start = end + 1;
    }
  }

  final String text;
  final PostTypography _type;

  /// The style of each character, on top of the one the text field has.
  final List<TextStyle?> _styles;
  final _widgets = <int, Widget>{};

  static const _hidden = TextStyle(
    fontSize: 0.01,
    letterSpacing: 0,
    color: Colors.transparent,
  );

  /// Adds [style] to the characters in [range].
  void paint(TextRange range, TextStyle style) {
    TextStyle? before;
    TextStyle? after;
    for (var i = range.start; i < range.end; i++) {
      // Neighbours mostly share a style; merge it once for all of them.
      if (after == null || !identical(_styles[i], before)) {
        before = _styles[i];
        after = before?.merge(style) ?? style;
      }
      _styles[i] = after;
    }
  }

  /// Shows [widget] in place of the single character at [offset].
  void embed(int offset, Widget widget) =>
      _widgets[offset] = ConstraintsTransformBox(
        // Leaves room for the caret at the end of the line. Without it, the
        // text layout swallows the line break after a widget of full width.
        constraintsTransform: (constraints) =>
            constraints.copyWith(maxWidth: constraints.maxWidth - 4),
        child: widget,
      );

  /// The styled text, as spans that together cover every character once.
  List<InlineSpan> build() {
    final spans = <InlineSpan>[];
    var start = 0;
    void flush(int end) {
      if (end > start) {
        spans.add(
          TextSpan(text: text.substring(start, end), style: _styles[start]),
        );
      }
      start = end;
    }

    for (var i = 0; i < text.length; i++) {
      if (_widgets[i] case final widget?) {
        flush(i);
        spans.add(WidgetSpan(child: widget));
        start = i + 1;
      } else if (!identical(_styles[i], _styles[start])) {
        flush(i);
      }
    }
    flush(text.length);
    return spans;
  }

  void _styleLine(String line, int start, bool isEditing) {
    final syntax = isEditing ? _type.syntax : _hidden;
    TextRange chars(int from, int to) =>
        TextRange(start: start + from, end: start + to);

    if (_rule.hasMatch(line)) {
      paint(chars(0, line.length), syntax);
      if (!isEditing) embed(start, const _Rule());
      return;
    }
    if (_heading.firstMatch(line) case final match?) {
      paint(chars(0, line.length), _type.heading(match[1]!.length));
      paint(chars(0, match.end), syntax);
    } else if (_quote.firstMatch(line) case final match?) {
      paint(chars(0, line.length), _type.quote);
      paint(chars(0, match.end), _type.bullet);
    } else if (listMarker.firstMatch(line) case final match?) {
      paint(chars(0, match.end), _type.bullet);
    }

    // Marks inside code are part of the code.
    final code = _code.allMatches(line).toList();
    for (final match in code) {
      paint(chars(match.start, match.end), _type.code);
      paint(chars(match.start, match.start + 1), syntax);
      paint(chars(match.end - 1, match.end), syntax);
    }
    final prose = code.isEmpty
        ? line
        : line.replaceAllMapped(_code, (match) => ' ' * match[0]!.length);

    for (final match in _link.allMatches(prose)) {
      final textEnd = match.start + 1 + match[1]!.length;
      paint(chars(match.start, match.start + 1), syntax);
      paint(chars(match.start + 1, textEnd), _type.link);
      paint(chars(textEnd, match.end), syntax);
    }
    for (final match in _tag.allMatches(prose)) {
      paint(chars(match.start, match.end), syntax);
    }
    _styleInline(prose, start, syntax);
  }

  void _styleInline(String source, int offset, TextStyle syntax) {
    for (final style in InlineStyle.values) {
      final width = style.mark.length;
      for (final match in style.pattern.allMatches(source)) {
        final start = offset + match.start;
        final end = offset + match.end;
        paint(
          TextRange(start: start + width, end: end - width),
          switch (style) {
            .bold => const TextStyle(fontWeight: .w700),
            .italic => const TextStyle(fontStyle: .italic),
            .strikethrough => const TextStyle(decoration: .lineThrough),
          },
        );
        _styleInline(match[1]!, start + width, syntax);
        paint(TextRange(start: start, end: start + width), syntax);
        paint(TextRange(start: end - width, end: end), syntax);
      }
    }
  }
}

/// What `---` becomes.
class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: double.infinity, height: 32, child: Divider());
}
