import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/app_clock.dart';
import '../../../core/l10n.dart';
import '../../../core/repo/content_repository.dart';
import '../../../core/repo/github_host.dart';
import '../../../core/repo/local_image.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/concurrency.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/strings.dart';
import '../../../core/widgets/date_chip.dart';
import '../../../core/widgets/editor_scaffold.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/image_inbox.dart';
import '../../../core/widgets/layout.dart';
import '../frontmatter.dart';
import '../post.dart';
import '../post_markup.dart';
import '../post_store.dart';
import 'editor_toolbar.dart';
import 'markdown_controller.dart';
import 'markdown_field.dart';
import 'post_details_panel.dart';

/// Writes a new post or edits an existing one.
class PostEditorPage extends StatefulWidget {
  const PostEditorPage({super.key, this.post, this.category = .diaries});

  /// The post to edit, or null to start a new one.
  final Post? post;

  /// What a new post is filed under to begin with.
  final PostCategory category;

  /// Opens the editor. Completes with the saved post, or null if the user left
  /// without saving.
  static Future<Post?> open(
    BuildContext context, {
    Post? post,
    PostCategory category = .diaries,
  }) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PostEditorPage(post: post, category: category),
    ),
  );

  @override
  State<PostEditorPage> createState() => _PostEditorPageState();
}

class _PostEditorPageState extends State<PostEditorPage> {
  late Post _draft;
  late final TextEditingController _title;
  late final MarkdownController _body;

  final _titleFocus = FocusNode();
  final _bodyFocus = FocusNode();
  final _undo = UndoHistoryController();
  final _status = ValueNotifier<String?>(null);
  late final _intake = ImageIntake((images) {
    if (mounted) _body.insertImages(images);
  });

  /// The state of the editor as one comparable value.
  Object get _contents => (_draft.meta, _title.text, _body.text);
  late final Object _initialContents;

  @override
  void initState() {
    super.initState();
    _draft =
        widget.post ??
        Post(
          meta: Frontmatter.empty.merge({
            'date': context.read<AppClock>().now.isoSecond,
            'category': widget.category.value,
          }),
        );
    _title = TextEditingController(text: _draft.title);
    _body = MarkdownController(_draft.body);
    _initialContents = _contents;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    _undo.dispose();
    _status.dispose();
    super.dispose();
  }

  void _setMeta(Map<String, Object?> changes) {
    if (!mounted) return;
    setState(() => _draft = _draft.copyWith(meta: _draft.meta.merge(changes)));
  }

  /// Continues the text where it ends, for taps on the empty space below it.
  void _continueWriting() {
    _bodyFocus.requestFocus();
    _body.selection = .collapsed(offset: _body.text.length);
  }

  // ── Saving ────────────────────────────────────────────────────────────────

  Future<Post?> _save() async {
    final l10n = context.l10n;
    if (_title.text.trim().isEmpty) {
      _titleFocus.requestFocus();
      context.notify(l10n.titleMissing);
      return null;
    }

    final store = context.read<PostStore>();
    final uploads = await _uploadImages();
    await store.load(); // A new post is numbered after the existing ones.
    final post = _compose(uploads, nextId: store.nextId);
    Future<Post> save({bool overwrite = false}) => store.save(
      post,
      original: widget.post,
      uploads: uploads.values.toList(),
      overwrite: overwrite,
    );

    try {
      return await save();
    } on StaleContent {
      if (!mounted) return null;
      final confirmed = await context.confirm(
        title: l10n.overwriteTitle,
        message: l10n.overwriteMessage,
        action: l10n.overwrite,
      );
      return confirmed ? save(overwrite: true) : null;
    }
  }

  /// Uploads the images that were added, reporting progress as it goes.
  Future<Map<LocalImage, FileChange>> _uploadImages() async {
    final repo = context.read<ContentRepository>();
    final l10n = context.l10n;
    final date = _draft.date ?? context.read<AppClock>().now;
    final images = _body.pickedImages;
    final uploads = <LocalImage, FileChange>{};
    await mapPooled(images, limit: 3, (image) async {
      uploads[image] = await repo.stage(
        image,
        directory: postImageDirectory,
        date: date,
      );
      _status.value = l10n.uploading(uploads.length, images.length);
    });
    _status.value = null;
    return uploads;
  }

  Post _compose(Map<LocalImage, FileChange> uploads, {required int? nextId}) {
    final title = {'title': _title.text.trim()};
    final meta = _draft.meta;
    return _draft.copyWith(
      meta: widget.post != null
          ? meta.merge(title)
          : Frontmatter.empty.merge({
              ...title,
              'id': _draft.id ?? nextId,
              for (final key in meta.keys)
                if (key != 'id') key: meta[key],
            }),
      body: trimBlankLines(
        _body.toMarkdown({
          for (final MapEntry(key: image, value: upload) in uploads.entries)
            image: '/${upload.path}',
        }),
      ),
    );
  }

  // ── Layout ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isNew = widget.post == null;
    return EditorScaffold(
      title: isNew ? l10n.newPost : l10n.editPost,
      saveLabel: isNew ? l10n.publish : l10n.save,
      changes: Listenable.merge([_title, _body]),
      hasChanges: () => _contents != _initialContents,
      onSave: _save,
      status: _status,
      shortcuts: {
        shortcut(LogicalKeyboardKey.keyB): () => _body.toggleInline(.bold),
        shortcut(LogicalKeyboardKey.keyI): () => _body.toggleInline(.italic),
      },
      endDrawer: PostDetailsPanel(post: _draft, onChanged: _setMeta),
      toolbar: EditorToolbar(
        controller: _body,
        undoController: _undo,
        onAddImages: () => _intake.add(LocalImage.pickMany()),
      ),
      intake: _intake,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: GestureDetector(
            behavior: .opaque,
            onTap: _continueWriting,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: ContentColumn(
                child: Padding(
                  padding: const .fromLTRB(24, 8, 24, 80),
                  child: _buildSheet(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSheet(BuildContext context) => Column(
    crossAxisAlignment: .start,
    children: [
      TextField(
        controller: _title,
        focusNode: _titleFocus,
        autofocus: widget.post == null,
        // Long titles wrap, but there are no line breaks in them.
        maxLines: null,
        inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
        textInputAction: .next,
        onSubmitted: (_) => _bodyFocus.requestFocus(),
        style: context.texts.headlineMedium,
        decoration: InputDecoration.collapsed(hintText: context.l10n.titleHint),
      ),
      const SizedBox(height: 16),
      _buildProperties(context),
      const SizedBox(height: 28),
      MarkdownField(
        controller: _body,
        focusNode: _bodyFocus,
        undoController: _undo,
        intake: _intake,
        hint: context.l10n.bodyHint,
      ),
    ],
  );

  Widget _buildProperties(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      DateChip(
        date: _draft.date,
        onChanged: (date) => _setMeta({'date': date.isoSecond}),
      ),
      for (final category in PostCategory.values)
        ChoiceChip(
          label: Text(switch (category) {
            .diaries => context.l10n.diaries,
            .letters => context.l10n.letters,
          }),
          showCheckmark: false,
          selected: _draft.isIn(category),
          onSelected: (_) => setState(() => _draft = _draft.movedTo(category)),
        ),
      Builder(
        builder: (context) => ActionChip(
          label: const Icon(Icons.tune_rounded, size: 18),
          tooltip: context.l10n.postDetails,
          onPressed: Scaffold.of(context).openEndDrawer,
        ),
      ),
    ],
  );
}
