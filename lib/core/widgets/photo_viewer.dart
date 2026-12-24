import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import '../theme/app_theme.dart';
import 'layout.dart';
import 'repo_image.dart';

/// Width to decode at when a photo takes up a good part of the page.
const largePhotoWidth = 1600;

/// Width to decode at when several photos share the page.
const smallPhotoWidth = 600;

/// One photo in a [PhotoViewer].
typedef ViewerPhoto = ({
  String path,
  String caption,

  /// Matches the [Hero] the photo flies in from.
  Object heroTag,

  /// The width that hero was decoded at. It is in memory already, so it can
  /// be shown while the original loads.
  int previewWidth,
});

/// Photos on a black background. Swipe or use the arrow keys to move between
/// them, pinch or scroll to zoom.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({
    super.key,
    required this.photos,
    this.initialIndex = 0,
    this.menuBuilder,
  });

  final List<ViewerPhoto> photos;
  final int initialIndex;

  /// Builds the menu for the photo at an index, if there is one.
  final Widget Function(int index)? menuBuilder;

  /// Opens the viewer on a single photo.
  static void open(BuildContext context, ViewerPhoto photo) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => PhotoViewer(photos: [photo])),
  );

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late int _index = widget.initialIndex;
  late final _pages = PageController(initialPage: _index);
  final _zoom = <int, PhotoViewController>{};

  @override
  void didUpdateWidget(PhotoViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The photo on show may have been the last one, and just been deleted.
    _index = _index.clamp(0, widget.photos.length - 1);
  }

  @override
  void dispose() {
    _pages.dispose();
    for (final controller in _zoom.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _move(int by) => _pages.animateToPage(
    (_index + by).clamp(0, widget.photos.length - 1),
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  void _zoomWithWheel(PointerSignalEvent event) {
    final controller = _zoom[_index];
    if (event is! PointerScrollEvent || controller == null) return;
    final factor = event.scrollDelta.dy > 0 ? 1 / 1.1 : 1.1;
    controller.scale = ((controller.scale ?? 1) * factor).clamp(0.5, 5);
  }

  Widget _arrow(IconData icon, int by) => Padding(
    padding: const .all(12),
    child: IconButton(
      icon: Icon(icon, size: 36),
      color: Colors.white70,
      onPressed: () => _move(by),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final caption = widget.photos[_index].caption;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _move(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _move(1),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.pop(context),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.black,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            leading: const CloseButton(),
            actions: [?widget.menuBuilder?.call(_index)],
          ),
          body: Stack(
            children: [
              Listener(
                onPointerSignal: _zoomWithWheel,
                child: PhotoViewGallery.builder(
                  pageController: _pages,
                  itemCount: widget.photos.length,
                  onPageChanged: (index) => setState(() => _index = index),
                  builder: (context, index) => .customChild(
                    controller: _zoom.putIfAbsent(
                      index,
                      PhotoViewController.new,
                    ),
                    heroAttributes: PhotoViewHeroAttributes(
                      tag: widget.photos[index].heroTag,
                    ),
                    minScale: PhotoViewComputedScale.contained,
                    maxScale: PhotoViewComputedScale.covered * 3,
                    child: _FullPhoto(widget.photos[index]),
                  ),
                ),
              ),
              if (caption.isNotEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(child: _Caption(caption)),
                ),
              // A mouse cannot swipe.
              if (!context.isCompact) ...[
                if (_index > 0)
                  Align(
                    alignment: .centerLeft,
                    child: _arrow(Icons.chevron_left_rounded, -1),
                  ),
                if (_index < widget.photos.length - 1)
                  Align(
                    alignment: .centerRight,
                    child: _arrow(Icons.chevron_right_rounded, 1),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The photo in full resolution, its preview standing in until it is decoded
/// so that neither the flight here nor the arrival shows a blank frame.
class _FullPhoto extends StatelessWidget {
  const _FullPhoto(this.photo);

  final ViewerPhoto photo;

  @override
  Widget build(BuildContext context) {
    final provider = RepoImageProvider.of(context, photo.path);
    return Image(
      image: provider,
      fit: .contain,
      frameBuilder: (_, child, frame, _) => frame != null
          ? child
          : Image(
              image: provider.resized(photo.previewWidth),
              fit: .contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
      errorBuilder: (_, _, _) => const Icon(
        Icons.broken_image_outlined,
        size: 48,
        color: Colors.white54,
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: .topCenter,
        end: .bottomCenter,
        colors: [Colors.transparent, Colors.black87],
      ),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const .fromLTRB(24, 48, 24, 24),
        child: Text(
          text,
          textAlign: .center,
          style: context.texts.bodyLarge?.copyWith(color: Colors.white),
        ),
      ),
    ),
  );
}

/// A photo on a page that opens full screen when tapped.
class ViewablePhoto extends StatefulWidget {
  const ViewablePhoto(
    this.path, {
    super.key,
    this.caption = '',
    this.decodeWidth = largePhotoWidth,
    this.expand = true,
  });

  final String path;
  final String caption;
  final int decodeWidth;

  /// See [RepoImage.expand].
  final bool expand;

  @override
  State<ViewablePhoto> createState() => _ViewablePhotoState();
}

class _ViewablePhotoState extends State<ViewablePhoto> {
  // Its own, because the same photo may be on the page more than once.
  final _heroTag = Object();

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => PhotoViewer.open(context, (
      path: widget.path,
      caption: widget.caption,
      heroTag: _heroTag,
      previewWidth: widget.decodeWidth,
    )),
    child: Hero(
      tag: _heroTag,
      child: RepoImage(
        widget.path,
        decodeWidth: widget.decodeWidth,
        expand: widget.expand,
      ),
    ),
  );
}
