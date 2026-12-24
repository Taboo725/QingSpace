import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n.dart';
import '../repo/content_repository.dart';
import '../theme/app_theme.dart';

/// Loads an image from the content repository, or from a full URL.
///
/// It is identified by its path alone. Which host serves it, the credentials
/// that takes and whether it is on disk already are settled while loading, so
/// everyone who asks for a path shares one decoded picture.
@immutable
class RepoImageProvider extends ImageProvider<RepoImageProvider> {
  const RepoImageProvider(this.path, this._repo);

  RepoImageProvider.of(BuildContext context, String path)
    : this(path, context.read<ContentRepository>());

  final String path;
  final ContentRepository _repo;

  static final _sizes = <String, Size>{};

  /// The largest size it has been decoded at in this session, if any. Lets a
  /// layout reserve the right space instead of jumping when the image arrives.
  Size? get size => _sizes[path];

  /// This image decoded no wider than [width] physical pixels.
  ImageProvider resized(int width) =>
      ResizeImage.resizeIfNeeded(width, null, this);

  @override
  Future<RepoImageProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    RepoImageProvider key,
    ImageDecoderCallback decode,
  ) {
    final stream = MultiFrameImageStreamCompleter(
      codec: _load(decode),
      scale: 1,
      debugLabel: path,
    );
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        final size = Size(
          info.image.width.toDouble(),
          info.image.height.toDouble(),
        );
        if (size > (_sizes[path] ?? Size.zero)) _sizes[path] = size;
        info.dispose();
        stream.removeListener(listener);
      },
      onError: (_, _) {
        stream.removeListener(listener);
        // Forget the failure, so that asking again tries again. Not right now:
        // the cache may only be about to take note of this image.
        scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      },
    );
    return stream..addListener(listener);
  }

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final file = await _repo.imageFile(path);
    return decode(await ui.ImmutableBuffer.fromFilePath(file.path));
  }

  @override
  bool operator ==(Object other) =>
      other is RepoImageProvider && other.path == path;

  @override
  int get hashCode => path.hashCode;

  @override
  String toString() => 'RepoImageProvider("$path")';
}

/// Shows the image at [path], with a placeholder while it loads and a way to
/// try again if it cannot be.
class RepoImage extends StatefulWidget {
  const RepoImage(
    this.path, {
    super.key,
    required this.decodeWidth,
    this.expand = true,
  });

  final String path;

  /// Width in physical pixels to decode at.
  ///
  /// Keep this close to the size on screen: decoded in full, a 4000 px photo
  /// takes some 64 MB of memory, against 2 MB at 600 px.
  final int decodeWidth;

  /// Whether to take up the full width even if the image is smaller.
  final bool expand;

  @override
  State<RepoImage> createState() => _RepoImageState();
}

class _RepoImageState extends State<RepoImage> {
  int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final provider = RepoImageProvider.of(context, widget.path);
    final size = provider.size;
    final image = Image(
      key: ValueKey(_attempt),
      image: provider.resized(widget.decodeWidth),
      fit: .cover,
      width: widget.expand ? double.infinity : null,
      frameBuilder: (context, child, frame, wasInMemory) {
        if (wasInMemory) return child;
        return frame == null
            ? ImagePlaceholder(height: size == null ? 200 : null)
            : _FadeIn(child: child);
      },
      errorBuilder: (context, _, _) => GestureDetector(
        onTap: () => setState(() => _attempt++),
        child: ImagePlaceholder(
          height: size == null ? 200 : null,
          icon: Icons.broken_image_outlined,
          message: context.l10n.imageFailed,
        ),
      ),
    );
    if (size == null) return image;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: widget.expand ? double.infinity : size.width,
      ),
      child: AspectRatio(aspectRatio: size.aspectRatio, child: image),
    );
  }
}

class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 250),
    builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
    child: child,
  );
}

/// Stands in for an image that is loading, missing or yet to be chosen.
class ImagePlaceholder extends StatelessWidget {
  const ImagePlaceholder({
    super.key,
    this.height,
    this.icon = Icons.image_outlined,
    this.message,
  });

  /// Fills the space it is given when null.
  final double? height;
  final IconData icon;
  final String? message;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    color: context.colors.surfaceContainer,
    alignment: .center,
    child: FittedBox(
      fit: .scaleDown,
      child: Column(
        spacing: 8,
        children: [
          Icon(icon, size: 32, color: context.colors.outline),
          if (message case final message?)
            Text(message, style: context.texts.bodySmall),
        ],
      ),
    ),
  );
}
