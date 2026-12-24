import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/list_widgets.dart';
import '../../core/widgets/photo_viewer.dart';
import '../../core/widgets/repo_image.dart';
import '../../core/widgets/store_view.dart';
import 'gallery_editor_page.dart';
import 'gallery_photo.dart';
import 'gallery_store.dart';

/// Matches a photo in the grid with the same one in the viewer.
Object _heroTag(GalleryPhoto photo) => ('gallery', photo.photo);

/// All pictures in a grid that keeps their proportions.
class GalleryPage extends StatelessWidget {
  const GalleryPage({super.key});

  void _view(BuildContext context, int index) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => _GalleryViewer(index)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton(
      onPressed: () => GalleryEditorPage.open(context),
      tooltip: context.l10n.newPhoto,
      heroTag: null,
      child: const Icon(Icons.add_a_photo_rounded),
    ),
    body: StoreView(
      store: context.read<GalleryStore>(),
      emptyIcon: Icons.photo_library_outlined,
      emptyMessage: context.l10n.noPhotos,
      builder: (context, photos) => LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return MasonryGridView.count(
            crossAxisCount: switch (width) {
              > 900 => 4,
              > 600 => 3,
              _ => 2,
            },
            mainAxisSpacing: 24,
            crossAxisSpacing: 20,
            padding: .fromLTRB(
              // Centres the grid once the window is wider than it needs.
              ((width - 1200) / 2).clamp(20, double.infinity),
              12,
              ((width - 1200) / 2).clamp(20, double.infinity),
              96,
            ),
            itemCount: photos.length,
            itemBuilder: (context, index) =>
                _GalleryTile(photos[index], onTap: () => _view(context, index)),
          );
        },
      ),
    ),
  );
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile(this.photo, {required this.onTap});

  final GalleryPhoto photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: .start,
      spacing: 10,
      children: [
        Hero(
          tag: _heroTag(photo),
          child: ClipRRect(
            borderRadius: .circular(16),
            child: RepoImage(photo.photo, decodeWidth: smallPhotoWidth),
          ),
        ),
        if (photo.caption.isNotEmpty)
          Text(
            photo.caption,
            maxLines: 3,
            overflow: .ellipsis,
            style: context.texts.titleSmall,
          ),
      ],
    ),
  );
}

/// The gallery full screen, starting from one photo.
class _GalleryViewer extends StatelessWidget {
  const _GalleryViewer(this.initialIndex);

  final int initialIndex;

  Future<void> _delete(BuildContext context, GalleryPhoto photo) async {
    final l10n = context.l10n;
    final store = context.read<GalleryStore>();
    final confirmed = await context.confirm(
      title: l10n.deletePhotoTitle,
      message: l10n.deletePhotoMessage,
      action: l10n.delete,
    );
    if (!confirmed || !context.mounted) return;
    await context.attempt(() => store.remove(photo), isBlocking: true);
    if (store.items.isEmpty && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final photos = context.watch<GalleryStore>().items;
    if (photos.isEmpty) return const ColoredBox(color: Colors.black);
    return PhotoViewer(
      initialIndex: initialIndex,
      photos: [
        for (final photo in photos)
          (
            path: photo.photo,
            caption: photo.caption,
            heroTag: _heroTag(photo),
            previewWidth: smallPhotoWidth,
          ),
      ],
      menuBuilder: (index) => RecordMenu(
        iconColor: Colors.white,
        onEdit: () => GalleryEditorPage.open(context, photo: photos[index]),
        onDelete: () => _delete(context, photos[index]),
      ),
    );
  }
}
