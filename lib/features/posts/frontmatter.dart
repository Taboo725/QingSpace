import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:yaml/yaml.dart';

import '../../core/utils/strings.dart';

/// The block of `key: value` lines at the top of a post.
///
/// Kept as source text, one entry per key. Changing a key rewrites its own
/// lines and nothing else, so whatever this app does not understand is still
/// there after a save.
@immutable
class Frontmatter {
  const Frontmatter._(this._entries);

  factory Frontmatter.parse(String source) {
    final entries = <_Entry>[];
    for (final line in const LineSplitter().convert(source)) {
      final isKey = _keyLine.hasMatch(line);
      if (isKey || entries.isEmpty) {
        entries.add(_Entry([line]));
      } else {
        entries.last.lines.add(line);
      }
    }
    return Frontmatter._(entries);
  }

  static const empty = Frontmatter._([]);

  /// Whether [key] can be written, and found again when it is read.
  static bool isValidKey(String key) {
    final line = '$key: x';
    if (_keyLine.firstMatch(line)?.group(1) != key) return false;
    try {
      final parsed = loadYaml(line);
      return parsed is Map && parsed.keys.single == key;
    } on YamlException {
      return false;
    }
  }

  final List<_Entry> _entries;

  /// The keys present, in file order.
  Iterable<String> get keys => _entries.map((entry) => entry.key).nonNulls;

  /// The value of [key]: a string, a list, or null when it is absent or blank.
  Object? operator [](String key) => _entries
      .where((entry) => entry.key?.toLowerCase() == key.toLowerCase())
      .firstOrNull
      ?.value;

  /// The value of [key] as one piece of text.
  String? text(String key) => textOrNull(this[key]);

  /// The value of [key] as a list; a lone value counts as a list of one.
  List<String> list(String key) => switch (this[key]) {
    null => const [],
    final List<Object?> items => [for (final item in items) ?textOrNull(item)],
    final value => ['$value'],
  };

  /// A copy with [changes] applied. A null or empty value removes the key.
  Frontmatter merge(Map<String, Object?> changes) {
    final entries = [..._entries];
    changes.forEach((key, value) {
      final index = entries.indexWhere(
        (entry) => entry.key?.toLowerCase() == key.toLowerCase(),
      );
      final old = index < 0 ? null : entries[index];
      final next = switch (value) {
        null || '' || [] => null,
        _ => _Entry([
          '${old?.key ?? key}: ${_encode(value)}',
          ...?old?.lines.skip(1).where(_isFiller),
        ]),
      };
      if (old == null) {
        if (next != null) entries.add(next);
      } else if (next == null) {
        entries.removeAt(index);
      } else if ('${old.value}' != '${next.value}') {
        entries[index] = next;
      }
    });
    return Frontmatter._(entries);
  }

  /// The source text, without the `---` fences.
  @override
  String toString() => _entries.expand((entry) => entry.lines).join('\n');

  @override
  bool operator ==(Object other) =>
      other is Frontmatter && other.toString() == toString();

  @override
  int get hashCode => toString().hashCode;
}

/// Whether [line] carries no value: a blank line or a comment.
bool _isFiller(String line) => RegExp(r'^\s*(#|$)').hasMatch(line);

/// Matches an unindented `key:`, but not the start of a bare URL.
final _keyLine = RegExp(
  r'^([^\s#:\-][^:]*?)\s*:(?!//)\s*(.*?)\s*$',
  dotAll: true, // a line may contain separators that are not line breaks here
);

class _Entry {
  _Entry(this.lines);

  /// The line with the key, then whatever belongs to it; or, before the first
  /// key, stray lines that belong to none.
  final List<String> lines;

  String? get key => _keyLine.firstMatch(lines.first)?.group(1);

  /// The parsed value.
  ///
  /// A value on the key's own line is read leniently, because it may have been
  /// written without the quotes YAML asks for — `title: Day 1: the sea #1` is
  /// all title. Anything that spans several lines is proper YAML.
  late final Object? value = () {
    final inline = _keyLine.firstMatch(lines.first)?.group(2);
    if (inline == null) return null;
    if (!lines.skip(1).every(_isFiller)) {
      try {
        if (loadYaml(lines.join('\n')) case YamlMap(:final values)) {
          return _plain(values.first);
        }
      } on YamlException {
        return lines.join('\n').substring(lines.first.indexOf(':') + 1).trim();
      }
    }
    if (inline.startsWith('[') && inline.endsWith(']')) {
      return [
        for (final item in _listItem.allMatches(
          inline.substring(1, inline.length - 1),
        ))
          ?textOrNull(_unquote(item[0]!.trim())),
      ];
    }
    return textOrNull(_unquote(inline));
  }();

  static Object? _plain(Object? node) => switch (node) {
    YamlList(:final nodes) => [for (final node in nodes) node.value],
    String() => textOrNull(node),
    _ => node,
  };

  static final _listItem = RegExp(
    r'''\s*(?:"(?:[^"\\]|\\.)*"|'(?:[^']|'')*')\s*(?=,|$)|[^,]+''',
  );

  static String _unquote(String text) {
    final isQuoted =
        text.length >= 2 &&
        (text[0] == '"' || text[0] == "'") &&
        text.endsWith(text[0]);
    if (!isQuoted) return text;
    try {
      return '${loadYaml(text)}';
    } on YamlException {
      return text; // `"a" and "b"` is not one quoted value
    }
  }
}

String _encode(Object value) => value is List
    ? '[${value.map((item) => _scalar('$item', inList: true)).join(', ')}]'
    : _scalar('$value');

/// [text] as it is when every reader gets it back unchanged, quoted otherwise.
String _scalar(String text, {bool inList = false}) {
  try {
    final readBack = inList
        ? (loadYaml('[$text]') as List).join('\u0000')
        : (loadYaml('key: $text') as Map)['key'];
    if ('$readBack' == text && _Entry._unquote(text) == text) return text;
  } on YamlException {
    // Not valid unquoted.
  }
  // JSON strings are valid YAML, escapes and all.
  return jsonEncode(text);
}
