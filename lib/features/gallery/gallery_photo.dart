import 'package:flutter/foundation.dart';

import '../../core/repo/yaml_store.dart';

/// A captioned picture in the gallery.
@immutable
class GalleryPhoto implements PhotoRecord {
  const GalleryPhoto({required this.photo, this.caption = '', this.date});

  /// Empty only while a new picture is still being uploaded.
  @override
  final String photo;
  final String caption;

  /// When it was taken. Entries from before dates were recorded have none.
  @override
  final DateTime? date;

  @override
  bool operator ==(Object other) =>
      other is GalleryPhoto &&
      other.photo == photo &&
      other.caption == caption &&
      other.date == date;

  @override
  int get hashCode => Object.hash(photo, caption, date);
}
