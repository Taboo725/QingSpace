import 'package:flutter/material.dart';

import '../l10n.dart';
import '../repo/local_image.dart';
import '../theme/app_theme.dart';
import 'image_inbox.dart';
import 'photo_viewer.dart';
import 'repo_image.dart';

/// Lets the user choose the one photo that goes with something.
///
/// Shows [picked] if there is one, or else the photo already stored at [path].
class PhotoField extends StatelessWidget {
  const PhotoField({
    super.key,
    this.path,
    this.picked,
    required this.intake,
    this.onRemoved,
  });

  final String? path;
  final LocalImage? picked;

  /// Takes the photo that the user chooses.
  final ImageIntake intake;

  /// Leaves the photo out again; null if there has to be one.
  final VoidCallback? onRemoved;

  void _pick() => intake.add(LocalImage.pick());

  @override
  Widget build(BuildContext context) {
    final photo = switch ((picked, path)) {
      (final picked?, _) => Image.memory(picked.bytes),
      (_, final path?) => RepoImage(path, decodeWidth: largePhotoWidth),
      _ => null,
    };
    return Material(
      color: context.colors.surfaceContainer,
      borderRadius: .circular(20),
      clipBehavior: .antiAlias,
      child: photo == null
          ? InkWell(
              onTap: _pick,
              child: ImagePlaceholder(
                height: 180,
                icon: Icons.add_photo_alternate_outlined,
                message: context.l10n.addPhoto,
              ),
            )
          : Stack(
              alignment: .topRight,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 480),
                  child: Center(heightFactor: 1, child: photo),
                ),
                Padding(
                  padding: const .all(8),
                  child: Row(
                    mainAxisSize: .min,
                    spacing: 8,
                    children: [
                      OverlayButton(
                        icon: Icons.sync_rounded,
                        tooltip: context.l10n.replacePhoto,
                        onPressed: _pick,
                      ),
                      if (onRemoved case final onRemoved?)
                        OverlayButton(
                          icon: Icons.close_rounded,
                          tooltip: context.l10n.removePhoto,
                          onPressed: onRemoved,
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// A small round button that stays visible on top of any photo.
class OverlayButton extends StatelessWidget {
  const OverlayButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(icon, size: 18),
    tooltip: tooltip,
    onPressed: onPressed,
    visualDensity: .compact,
    style: IconButton.styleFrom(
      backgroundColor: Colors.black54,
      foregroundColor: Colors.white,
    ),
  );
}
