import 'package:flutter/foundation.dart';

import '../../core/repo/yaml_store.dart';
import '../gallery/gallery_photo.dart';
import '../moments/moment.dart';

/// Something from the past worth showing again.
@immutable
class Memory {
  const Memory(this.record, {required this.isOnThisDay});

  final PhotoRecord record;

  /// Whether it happened on today's date in an earlier year.
  final bool isOnThisDay;

  String get text => switch (record) {
    Moment(:final content) => content,
    GalleryPhoto(:final caption) => caption,
    _ => '',
  };
}

/// What to pick today's memory from: everything recorded on this day in earlier
/// years, or simply everything when there is no such thing.
List<Memory> memoriesFor(DateTime today, Iterable<PhotoRecord> records) {
  bool isOnThisDay(PhotoRecord record) => switch (record.date) {
    final date? =>
      date.month == today.month &&
          date.day == today.day &&
          date.year < today.year,
    null => false,
  };

  final all = [
    for (final record in records)
      Memory(record, isOnThisDay: isOnThisDay(record)),
  ];
  final onThisDay = all.where((memory) => memory.isOnThisDay).toList();
  return onThisDay.isEmpty ? all : onThisDay;
}
