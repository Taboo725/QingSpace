import 'package:flutter/foundation.dart';

import '../../core/repo/yaml_store.dart';

/// A short note about one point in time.
@immutable
class Moment implements PhotoRecord {
  const Moment({
    required this.date,
    required this.content,
    this.photo,
    this.mood,
  });

  @override
  final DateTime date;
  final String content;
  @override
  final String? photo;

  /// An emoji.
  final String? mood;

  @override
  bool operator ==(Object other) =>
      other is Moment &&
      other.date == date &&
      other.content == content &&
      other.photo == photo &&
      other.mood == mood;

  @override
  int get hashCode => Object.hash(date, content, photo, mood);
}
