import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/list_widgets.dart';
import '../../core/widgets/store_view.dart';
import 'editor/post_editor_page.dart';
import 'post.dart';
import 'post_card.dart';
import 'post_page.dart';
import 'post_store.dart';

enum _Order { newest, oldest, title }

/// Lists the posts in one category, or all of them.
class PostsPage extends StatefulWidget {
  const PostsPage({super.key, this.category});

  final PostCategory? category;

  @override
  State<PostsPage> createState() => _PostsPageState();
}

class _PostsPageState extends State<PostsPage> {
  _Order _order = .newest;

  /// The posts to list, in the chosen order. The store has newest first.
  List<Post> _arrange(PostStore store) {
    final posts = store.inCategory(widget.category);
    return switch (_order) {
      .newest => posts,
      .oldest => posts.reversed.toList(),
      .title => [
        ...posts,
      ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase())),
    };
  }

  Future<void> _write() =>
      PostEditorPage.open(context, category: widget.category ?? .diaries);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = context.read<PostStore>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        onPressed: _write,
        tooltip: l10n.newPost,
        heroTag: null,
        child: const Icon(Icons.edit_rounded),
      ),
      body: ContentColumn(
        child: StoreView(
          store: store,
          emptyIcon: Icons.auto_stories_outlined,
          emptyMessage: l10n.noPosts,
          isEmpty: (_) => store.inCategory(widget.category).isEmpty,
          builder: (context, _) {
            final posts = _arrange(store);
            return ListView.builder(
              padding: const .only(bottom: 96),
              itemCount: posts.length + 1,
              itemBuilder: (context, index) => index == 0
                  ? _buildHeader(posts.length)
                  : _buildCard(posts[index - 1]),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(int count) {
    final l10n = context.l10n;
    return ListHeader(
      summary: l10n.postCount(count),
      actions: [
        PopupMenuButton<_Order>(
          icon: const Icon(Icons.sort_rounded),
          tooltip: l10n.sort,
          initialValue: _order,
          onSelected: (order) => setState(() => _order = order),
          itemBuilder: (_) => [
            PopupMenuItem(value: .newest, child: Text(l10n.newestFirst)),
            PopupMenuItem(value: .oldest, child: Text(l10n.oldestFirst)),
            PopupMenuItem(value: .title, child: Text(l10n.byTitle)),
          ],
        ),
      ],
    );
  }

  Widget _buildCard(Post post) => Padding(
    padding: const .fromLTRB(24, 8, 24, 8),
    child: PostCard(
      post: post,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => PostPage(post)),
      ),
    ),
  );
}
