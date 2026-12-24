import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/photo_viewer.dart';
import 'editor/post_editor_page.dart';
import 'post.dart';
import 'post_markup.dart';
import 'post_store.dart';
import 'post_typography.dart';

/// Shows one post for reading.
class PostPage extends StatefulWidget {
  const PostPage(this.post, {super.key});

  final Post post;

  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  late Post _post = widget.post;

  /// A comfortable pace for Chinese, in characters per minute.
  static const _readingSpeed = 400;

  Future<void> _edit() async {
    final saved = await PostEditorPage.open(context, post: _post);
    if (saved != null) setState(() => _post = saved);
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final navigator = Navigator.of(context);
    final confirmed = await context.confirm(
      title: l10n.deletePostTitle,
      message: l10n.deletePostMessage,
      action: l10n.delete,
    );
    if (!confirmed || !mounted) return;
    final store = context.read<PostStore>();
    final deleted = await context.attempt(
      () => store.delete(_post),
      isBlocking: true,
    );
    if (deleted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final words = countWords(_post.body);
    final isWide = MediaQuery.sizeOf(context).width > contentWidth + 100;
    final article = Padding(
      padding: .symmetric(horizontal: isWide ? 56 : 24, vertical: 32),
      child: _Article(_post),
    );

    return Scaffold(
      backgroundColor: isWide ? null : context.colors.surface,
      appBar: AppBar(
        backgroundColor: isWide ? null : context.colors.surface,
        title: Text(
          context.l10n.readingTime(words, (words / _readingSpeed).ceil()),
          style: context.texts.bodySmall,
        ),
        centerTitle: true,
        actions: [
          if (_post.problem == null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: context.l10n.edit,
              onPressed: _edit,
            ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: context.l10n.delete,
            onPressed: _delete,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        child: ContentColumn(
          child: isWide
              ? Padding(
                  padding: const .symmetric(vertical: 24),
                  child: Card(child: article),
                )
              : article,
        ),
      ),
    );
  }
}

class _Article extends StatelessWidget {
  const _Article(this.post);

  final Post post;

  @override
  Widget build(BuildContext context) => SelectionArea(
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        Text(post.title, style: context.texts.headlineMedium),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            if (post.id case final id?) _Fact(Icons.tag_rounded, '$id'),
            if (post.date case final date?)
              _Fact(Icons.calendar_today_outlined, context.l10n.date(date)),
            if (post.authors.isNotEmpty)
              _Fact(Icons.person_outline_rounded, post.authors.join(' & ')),
            for (final tag in post.tags) _Fact(Icons.sell_outlined, tag),
          ],
        ),
        const Padding(padding: .symmetric(vertical: 28), child: Divider()),
        if (post.problem case final problem?)
          Text(context.l10n.describe(problem), style: context.texts.bodyLarge)
        else
          PostBody(post.body),
      ],
    ),
  );
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: .min,
    spacing: 6,
    children: [
      Icon(icon, size: 14, color: context.colors.onSurfaceVariant),
      Text(text, style: context.texts.bodySmall),
    ],
  );
}

/// Renders the Markdown of a post.
class PostBody extends StatelessWidget {
  const PostBody(this.markdown, {super.key});

  final String markdown;

  @override
  Widget build(BuildContext context) => MarkdownBody(
    data: separateImages(markdown),
    styleSheet: PostTypography.of(context).styleSheet,
    inlineSyntaxes: inlineStyleSyntaxes,
    // Line breaks appear where they were typed, as they do in the editor.
    softLineBreak: true,
    onTapLink: (_, href, _) {
      if (Uri.tryParse(href ?? '') case final url?) launchUrl(url);
    },
    imageBuilder: (uri, _, alt) => PostFigure(
      caption: alt ?? '',
      image: ViewablePhoto(
        ImageMarkup.pathOf('$uri'),
        caption: alt ?? '',
        expand: false,
      ),
    ),
  );
}
