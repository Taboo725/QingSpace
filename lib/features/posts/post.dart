import 'package:flutter/foundation.dart';

import '../../core/utils/dates.dart';
import '../../core/utils/strings.dart';
import 'frontmatter.dart';
import 'post_markup.dart';

/// The two kinds of post the app has a page for.
enum PostCategory {
  diaries('Diaries'),
  letters('Letters');

  const PostCategory(this.value);

  /// How it is written in frontmatter.
  final String value;
}

/// A diary entry or letter: one Markdown file under `data/posts/`.
@immutable
class Post {
  Post({this.path = '', this.sha, Frontmatter? meta, this.body = ''})
    : meta = meta ?? Frontmatter.empty,
      problem = null;

  /// A file that is there but cannot be read, because of [problem].
  Post.unreadable(this.path, FormatException this.problem)
    : sha = null,
      meta = Frontmatter.empty,
      body = '';

  /// Throws a [FormatException] if the frontmatter is malformed.
  factory Post.parse(String source, {String path = '', String? sha}) {
    // Only at the very start: further down, `---` is a horizontal rule.
    final match = _frontmatter.matchAsPrefix(source);
    return Post(
      path: path,
      sha: sha,
      meta: match == null ? null : Frontmatter.parse(match[1]!),
      body: trimBlankLines(source.substring(match?.end ?? 0)),
    );
  }

  static const directory = 'data/posts';

  static final _frontmatter = RegExp(
    r'---[ \t]*\r?\n(.*?)\r?\n?^---[ \t]*(?:\r?\n|$)',
    dotAll: true,
    multiLine: true,
  );

  /// Keys with a control of their own; all others are [customFields].
  static const _knownKeys = {
    'title',
    'id',
    'date',
    'category',
    'author',
    'tags',
    'abstract',
  };

  /// Repository path; empty for a post that has never been saved.
  final String path;

  /// Git hash of the file, which changes whenever the file does; null for a
  /// post that has never been saved.
  final String? sha;

  final Frontmatter meta;
  final String body;

  /// Why the file cannot be read, or null if it can.
  final FormatException? problem;

  late final String title =
      meta.text('title') ??
      path.split('/').last.replaceFirst(RegExp(r'\.md$'), '');

  late final DateTime? date = parseDate(meta.text('date'));

  late final int? id = int.tryParse(meta.text('id') ?? '');

  /// The page it is listed on, or null if it does not ask to be on any.
  ///
  /// With a category the app does not know, or if it cannot be read at all, it
  /// goes with the diaries: there it is noticed.
  late final PostCategory? category = switch (meta.text('category')) {
    null when problem == null => null,
    final name => PostCategory.values.firstWhere(
      (category) => category.value == name,
      orElse: () => .diaries,
    ),
  };

  /// The summary shown in lists.
  late final String? abstract = meta.text('abstract');

  late final List<String> authors = meta.list('author');
  late final List<String> tags = meta.list('tags');

  /// The keys in the frontmatter that this app has no control for.
  late final List<String> customFields = [...meta.keys.where(isCustomField)];

  /// Whether [name] is free for a field of the user's own.
  static bool isCustomField(String name) => !_knownKeys.contains(name);

  /// Repository paths and URLs of the images in the body.
  late final Set<String> images = {
    for (final image in ImageMarkup.allIn(body)) image.path,
  };

  Post copyWith({String? path, Frontmatter? meta, String? body}) => Post(
    path: path ?? this.path,
    sha: sha,
    meta: meta ?? this.meta,
    body: body ?? this.body,
  );

  /// The contents of the file.
  String toMarkdown() => '---\n$meta\n---\n\n$body\n';

  /// The title as a file name, safe on every platform and without extension.
  String get fileName =>
      textOrNull(title.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '')) ??
      'untitled';
}
