import 'package:flutter/foundation.dart';

import '../../../core/repo/local_image.dart';
import '../post_markup.dart';

/// A picture in the text of a post being edited.
@immutable
class InlineImage {
  /// One that the post already refers to as [reference].
  const InlineImage.stored(String this.reference, {this.alt = '', this.source})
    : picked = null;

  /// One that has just been added and is uploaded when the post is saved.
  const InlineImage.picked(LocalImage this.picked, {this.alt = ''})
    : reference = null,
      source = null;

  /// Reads one from text that is opened, typed or pasted.
  factory InlineImage.fromMarkup(ImageMarkup markup) =>
      switch (_copied[markup.reference]) {
        final picked? => InlineImage.picked(picked, alt: markup.alt),
        null => InlineImage.stored(
          markup.reference,
          alt: markup.alt,
          source: markup.source,
        ),
      };

  /// Pictures on the clipboard that are not in the repository yet, by the
  /// reference that stands for them there.
  static final _copied = <String, LocalImage>{};

  final String? reference;
  final LocalImage? picked;

  /// Its description, shown as a caption.
  final String alt;

  /// The markup it was read from, so that saving does not reword it.
  final String? source;

  InlineImage withAlt(String alt) => picked == null
      ? InlineImage.stored(reference!, alt: alt)
      : InlineImage.picked(picked!, alt: alt);

  /// Markup for it, given the [path] it has been uploaded to if it was picked.
  String toMarkdown([String? path]) {
    final target = reference ?? path;
    if (target == null) throw StateError('The picture has not been uploaded');
    return source ?? '![$alt]($target)';
  }

  /// Markup that can be pasted into any post while the app is running.
  String toClipboard() {
    if (picked case final picked?) {
      final name = 'picture-${identityHashCode(picked)}';
      _copied[name] = picked;
      return toMarkdown(name);
    }
    return toMarkdown();
  }
}
