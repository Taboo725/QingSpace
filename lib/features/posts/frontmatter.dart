import 'package:flutter/foundation.dart';
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

import '../../core/utils/strings.dart';

/// The properties at the top of a post: a YAML map between two `---` lines.
///
/// Kept as source text and edited in place, so comments and properties this app
/// does not know about are still there after a save.
@immutable
class Frontmatter {
  const Frontmatter._(this._source, this._fields);

  /// Throws a [FormatException] if [source] is not a map.
  factory Frontmatter.parse(String source) => switch (loadYamlNode(source)) {
    final YamlMap fields => Frontmatter._(source, fields),
    YamlScalar(value: null) => empty,
    _ => throw const FormatException('Not a YAML map'),
  };

  static final empty = Frontmatter._('', YamlMap());

  final String _source;
  final YamlMap _fields;

  /// The names of the properties, in the order they are written.
  Iterable<String> get keys => _fields.keys.whereType();

  /// The value of [key]: text, a list of texts, or null when there is none.
  Object? operator [](String key) => _valueOf(_fields.nodes[key]);

  /// The value of [key] if it is a single one.
  String? text(String key) => switch (this[key]) {
    final String text => text,
    _ => null,
  };

  /// The value of [key] as a list; a single one counts as a list of one.
  List<String> list(String key) => switch (this[key]) {
    final List<String> items => items,
    final String item => [item],
    _ => const [],
  };

  static Object? _valueOf(YamlNode? node) => switch (node) {
    YamlList(:final nodes) => [
      for (final item in nodes) ?textOrNull(_valueOf(item)),
    ],
    YamlScalar(:final String value) => textOrNull(value),
    // Numbers and the like as they are written: 1.10 is not 1.1 in a title.
    YamlScalar(:final value?) => textOrNull(node.span.text) ?? '$value',
    YamlMap(:final value) => value,
    _ => null,
  };

  /// A copy with [changes] applied. A null or empty value removes the key.
  Frontmatter merge(Map<String, Object?> changes) {
    final values = changes.map((key, value) => MapEntry(key, _written(value)));
    final yaml = YamlEditor(_source);
    if (_fields.isEmpty) {
      // One by one, the editor would put the names in alphabetical order.
      yaml.update([], {
        for (final MapEntry(:key, :value) in values.entries)
          if (value != null) key: null,
      });
    }
    values.forEach((key, value) {
      if (value != null) {
        if (!_isSame(value, this[key])) yaml.update([key], value);
      } else if (_fields.containsKey(key)) {
        yaml.remove([key]);
      }
    });
    return Frontmatter.parse('$yaml'.trimRight());
  }

  /// [value] the way it is put in the file, or null if there is nothing to it.
  static Object? _written(Object? value) => switch (value) {
    null || '' || [] => null,
    // On one line: `tags: [sea, summer]`.
    List() => wrapAsYamlNode(value, collectionStyle: .FLOW),
    _ => value,
  };

  static bool _isSame(Object written, Object? read) => switch (written) {
    final List<Object?> items => read is List && listEquals(items, read),
    _ => '$written' == read,
  };

  /// The source text, without the `---` lines.
  @override
  String toString() => _source;

  @override
  bool operator ==(Object other) =>
      other is Frontmatter && other._source == _source;

  @override
  int get hashCode => _source.hashCode;
}
