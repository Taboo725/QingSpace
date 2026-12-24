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

  /// How it is written in frontmatter; read back case-insensitively.
  final String value;

  bool matches(String category) =>
      category.toLowerCase() == value.toLowerCase();
}

/// A diary entry or letter: one Markdown file under `data/posts/`.
@immutable
class Post {
  Post({
    this.path = '',
    this.sha,
    this.meta = Frontmatter.empty,
    this.body = '',
  }) : isReadable = true;

  /// A file that is there but cannot be shown, as it is not in UTF-8.
  Post.unreadable(this.path)
    : sha = null,
      meta = Frontmatter.empty,
      body = '',
      isReadable = false;

  factory Post.parse(String source, {String path = '', String? sha}) {
    // Only at the very start: further down, `---` is a horizontal rule.
    final match = _frontmatter.matchAsPrefix(source);
    return Post(
      path: path,
      sha: sha,
      meta: match == null ? Frontmatter.empty : Frontmatter.parse(match[1]!),
      body: trimBlankLines(source.substring(match?.end ?? 0)),
    );
  }

  static const directory = 'data/posts';

  static final _frontmatter = RegExp(
    r'^\uFEFF?---[ \t]*\r?\n(.*?)\r?\n?^---[ \t]*(?:\r?\n|$)',
    dotAll: true,
    multiLine: true,
  );

  /// `2025-04-29-title`, the naming scheme of the oldest posts.
  static final _datedName = RegExp(r'^(\d{4}-\d{2}-\d{2})-(.*)$');

  /// Keys with a typed getter; all others are [customFields].
  static const _knownKeys = {
    'title',
    'id',
    'date',
    'category',
    'categories',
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

  final bool isReadable;

  /// The file name without its extension.
  String get _name => path
      .split('/')
      .last
      .replaceFirst(RegExp(r'\.md$', caseSensitive: false), '');

  /// The `2025-04-29` a file name starts with, if it does.
  String? get datePrefix => _datedName.firstMatch(_name)?[1];

  late final String title =
      meta.text('title') ?? _datedName.firstMatch(_name)?[2] ?? _name;

  late final DateTime? date = parseDate(meta['date']) ?? parseDate(datePrefix);

  late final int? id = int.tryParse(meta.text('id') ?? '');

  /// The summary shown in lists. Imported posts use dashes and dots for "none".
  late final String? abstract = switch (meta.text('abstract')) {
    '---' || '...' => null,
    final text => text,
  };

  late final List<String> authors = meta.list('author');
  late final List<String> tags = meta.list('tags');
  late final List<String> categories = [
    ...meta.list('category'),
    ...meta.list('categories'),
  ];

  /// The keys in the frontmatter that this app has no control for.
  late final List<String> customFields = [
    for (final key in meta.keys)
      if (!_knownKeys.contains(key.toLowerCase())) key,
  ];

  /// Whether the user may add a field called [name].
  static bool isValidField(String name) =>
      !_knownKeys.contains(name.toLowerCase()) && Frontmatter.isValidKey(name);

  /// Repository paths and URLs of the images in the body.
  late final Set<String> images = imagesIn(body);

  bool isIn(PostCategory category) => categories.any(category.matches);

  /// Files it under [category] rather than the one it is in now. Categories
  /// that are not one of the app's own stay as they are.
  Post movedTo(PostCategory category) {
    final others = [
      for (final other in categories)
        if (!PostCategory.values.any((known) => known.matches(other))) other,
    ];
    return copyWith(
      meta: meta.merge({
        'category': others.isEmpty ? category.value : null,
        'categories': [
          if (others.isNotEmpty) ...[category.value, ...others],
        ],
      }),
    );
  }

  Post copyWith({String? path, Frontmatter? meta, String? body}) => Post(
    path: path ?? this.path,
    sha: sha,
    meta: meta ?? this.meta,
    body: body ?? this.body,
  );

  /// The contents of the file.
  String toMarkdown() => '---\n$meta\n---\n\n$body\n';

  /// A file name for this post, safe on every platform and without extension.
  ///
  /// Follows the title. Names that carried a date keep doing so.
  String get fileName {
    final safe = textOrNull(
      title.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), ''),
    );
    final name = safe ?? 'untitled';
    return datePrefix == null ? name : '${date?.isoDay ?? datePrefix}-$name';
  }
}
