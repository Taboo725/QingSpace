import 'package:flutter/foundation.dart';

/// A version number that compares as numbers: 1.10 comes after 1.9.
@immutable
class SemanticVersion implements Comparable<SemanticVersion> {
  const SemanticVersion(
    this.major,
    this.minor,
    this.patch, [
    this.preRelease = '',
  ]);

  final int major;
  final int minor;
  final int patch;

  /// What follows a dash or plus, as in `1.2.0-beta.1`; empty for a release.
  final String preRelease;

  static final _pattern = RegExp(
    r'^v?(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:[-+](.*))?$',
  );

  /// Reads `1.2.3`, `v1.2` or `1.2.3-beta.1`; null for anything else.
  static SemanticVersion? tryParse(String text) {
    final match = _pattern.firstMatch(text.trim());
    if (match == null) return null;
    int number(int group) => int.parse(match[group] ?? '0');
    return SemanticVersion(number(1), number(2), number(3), match[4] ?? '');
  }

  @override
  int compareTo(SemanticVersion other) {
    for (final (mine, theirs) in [
      (major, other.major),
      (minor, other.minor),
      (patch, other.patch),
    ]) {
      if (mine != theirs) return mine.compareTo(theirs);
    }
    // 1.0.0-beta comes before 1.0.0.
    if (preRelease.isEmpty != other.preRelease.isEmpty) {
      return preRelease.isEmpty ? 1 : -1;
    }
    return preRelease.compareTo(other.preRelease);
  }

  bool operator >(SemanticVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is SemanticVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch, preRelease);

  @override
  String toString() =>
      '$major.$minor.$patch${preRelease.isEmpty ? '' : '-$preRelease'}';
}
