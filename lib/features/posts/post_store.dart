import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../../core/repo/content_repository.dart';
import '../../core/repo/content_store.dart';
import '../../core/repo/git_hash.dart';
import '../../core/repo/github_host.dart';
import '../../core/utils/concurrency.dart';
import 'post.dart';
import 'post_markup.dart';

/// The posts under `data/posts/`, newest first.
class PostStore extends ContentStore<Post> {
  PostStore(super.repo);

  /// Posts this session has seen, by path and git hash. A refresh only has to
  /// fetch what changed, and a refresh that failed half-way picks up there.
  final _known = <(String path, String sha), Post>{};

  @override
  Future<List<Post>> fetch() async {
    final files = await repo.list(Post.directory);
    final posts = await mapPooled(
      files.where((file) => file.path.toLowerCase().endsWith('.md')),
      (file) async => _known[(file.path, file.sha)] ?? await _read(file.path),
    );
    // One may have been deleted since the files were listed.
    return _sorted(posts.nonNulls);
  }

  Future<Post?> _read(String path) async {
    try {
      final file = await repo.readText(path);
      return file == null
          ? null
          : _remember(Post.parse(file.text, path: path, sha: file.sha));
    } on FormatException {
      return Post.unreadable(path);
    }
  }

  Post _remember(Post post) => _known[(post.path, post.sha!)] = post;

  /// The posts in [category], or all of them. Files that cannot be read could
  /// be in any; they are listed with the diaries, so as not to go unnoticed.
  List<Post> inCategory(PostCategory? category) => category == null
      ? items
      : [
          for (final post in items)
            if (post.isReadable ? post.isIn(category) : category == .diaries)
              post,
        ];

  /// The number to give the next post, if the others are known.
  int? get nextId => isLoaded
      ? items.map((post) => post.id ?? 0).fold(items.length, max) + 1
      : null;

  /// Writes [draft] and [uploads] as one commit and returns the saved post.
  ///
  /// When [original] is given it is replaced: its file moves if the title did,
  /// and images it no longer shows are deleted. Throws [StaleContent] if its
  /// file has changed since it was read, unless told to [overwrite].
  Future<Post> save(
    Post draft, {
    Post? original,
    List<FileChange> uploads = const [],
    bool overwrite = false,
  }) async {
    final markdown = draft.toMarkdown();
    late Post saved;
    await repo.commit(
      '${original == null ? 'Add' : 'Update'} post: ${draft.title}',
      (tip) async {
        final files = await tip.files;
        if (original != null && !overwrite) _checkUnchanged(original, files);
        saved = Post(
          path: _pathFor(draft, original, files.keys),
          sha: gitHash(utf8.encode(markdown)),
          meta: draft.meta,
          body: draft.body,
        );
        return [
          FileChange.write(saved.path, markdown),
          if (original != null) ...[
            if (original.path != saved.path) FileChange.delete(original.path),
            ...await _discardImages(original, tip, replacement: saved),
          ],
          ...await _restoreImages(saved, files, uploads),
          ...uploads,
        ];
      },
    );
    _replace(original, _remember(saved));
    return saved;
  }

  /// Deletes [post] together with the images only it uses. Throws
  /// [StaleContent] if its file has changed since it was read.
  Future<void> delete(Post post) async {
    await repo.commit('Delete post: ${post.title}', (tip) async {
      _checkUnchanged(post, await tip.files);
      return [FileChange.delete(post.path), ...await _discardImages(post, tip)];
    });
    _replace(post, null);
  }

  void _checkUnchanged(Post post, Map<String, String> files) {
    if (post.isReadable && files[post.path] != post.sha) {
      throw const StaleContent();
    }
  }

  void _replace(Post? old, Post? next) {
    if (!isLoaded) return invalidate();
    publish(
      _sorted([
        for (final post in items)
          if (post.path != old?.path) post,
        ?next,
      ]),
    );
  }

  // ── Images ────────────────────────────────────────────────────────────────

  static final _textFile = RegExp(r'\.(md|ya?ml|json|txt|html?)$');

  /// Deletes the images of [post] that nothing will refer to any more, now that
  /// it is gone or makes way for its [replacement].
  ///
  /// What else refers to them is judged by every text file in the repository as
  /// it is now. This device may not have seen the latest ones yet, and there
  /// are more ways to use an image than to show it in a post.
  Future<List<FileChange>> _discardImages(
    Post post,
    RepoSnapshot tip, {
    Post? replacement,
  }) async {
    final text = replacement?.toMarkdown() ?? '';
    final candidates = [
      for (final image in post.images)
        if (image.startsWith('$postImageDirectory/') && !mentions(text, image))
          image,
    ];
    if (candidates.isEmpty) return const [];

    final files = await tip.files;
    try {
      final texts = await mapPooled(
        files.keys.where(
          (path) => path != post.path && _textFile.hasMatch(path),
        ),
        (path) async =>
            _known[(path, files[path])]?.toMarkdown() ??
            await tip.readText(path) ??
            '',
      );
      return [
        for (final image in candidates)
          if (!texts.any((text) => mentions(text, image)))
            FileChange.delete(image),
      ];
    } on FormatException {
      return const []; // A file nobody can read may refer to any of them.
    }
  }

  /// Brings back images that [post] shows but that have been deleted, as far as
  /// this device has a copy: they may have been cut from another post, or been
  /// removed by someone whose version this one replaces.
  Future<List<FileChange>> _restoreImages(
    Post post,
    Map<String, String> files,
    List<FileChange> uploads,
  ) async {
    final present = {...files.keys, for (final upload in uploads) upload.path};
    return [
      for (final image in post.images.difference(present))
        if (image.startsWith('$postImageDirectory/'))
          ?await repo.restore(image),
    ];
  }

  // ── Files ─────────────────────────────────────────────────────────────────

  /// Where to store [draft], without touching any of the [files] of others.
  ///
  /// The name follows the title, so it only changes when that does.
  static String _pathFor(Post draft, Post? original, Iterable<String> files) {
    final name = draft.fileName;
    if (original != null && original.fileName == name) return original.path;
    // Compared without case, as most file systems a clone may end up on do.
    final taken = {
      for (final path in files)
        if (path != original?.path) path.toLowerCase(),
    };
    for (var suffix = 1; ; suffix++) {
      final unique = suffix == 1 ? name : '$name-$suffix';
      final path = '${Post.directory}/$unique.md';
      if (!taken.contains(path.toLowerCase())) return path;
    }
  }

  static List<Post> _sorted(Iterable<Post> posts) =>
      posts.toList()..sort((a, b) {
        final byDate = (b.date ?? _undated).compareTo(a.date ?? _undated);
        return byDate != 0 ? byDate : b.title.compareTo(a.title);
      });

  static final _undated = DateTime(0);
}
