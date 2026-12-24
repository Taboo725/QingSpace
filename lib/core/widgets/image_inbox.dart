import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../repo/local_image.dart';
import '../theme/app_theme.dart';
import '../utils/log.dart';
import 'feedback.dart';

/// Takes pictures into something that is being edited.
///
/// Reading and converting them takes a moment, in which the user may already
/// press save. Waiting for [settled] makes sure they are not left behind.
class ImageIntake {
  ImageIntake(this._onImages);

  final ValueChanged<List<LocalImage>> _onImages;

  /// Completes once everything that was on its way has arrived.
  Future<void> get settled => _settled;
  Future<void> _settled = Future.value();

  /// Passes on [images] as soon as they are ready.
  void add(Future<List<LocalImage>> images) {
    final arrival = images.then((images) {
      if (images.isNotEmpty) _onImages(images);
    }, onError: (Object error) => logFailure('Pictures got lost', error));
    _settled = Future.wait([_settled, arrival]);
  }
}

/// Lets images be dropped onto [child] from the desktop, or be pasted into a
/// text field within it.
class ImageInbox extends StatefulWidget {
  const ImageInbox({
    super.key,
    required this.intake,
    required this.isOpen,
    required this.child,
  });

  final ImageIntake intake;

  /// Whether to accept anything at the moment.
  final bool isOpen;
  final Widget child;

  @override
  State<ImageInbox> createState() => _ImageInboxState();
}

class _ImageInboxState extends State<ImageInbox> {
  bool _isHovering = false;

  Future<List<LocalImage>> _read(List<DropItem> files) async {
    final images = await LocalImage.fromFiles(files);
    if (images.length < files.length && mounted) {
      context.notify(context.l10n.notAPicture);
    }
    return images;
  }

  Future<List<LocalImage>> _paste(VoidCallback pasteText) async {
    // Office programs offer copied text as a picture too, so text goes first.
    if (!await Clipboard.hasStrings()) return LocalImage.fromClipboard();
    pasteText();
    return const [];
  }

  @override
  Widget build(BuildContext context) => DropTarget(
    // The plugin does not notice when another page or dialog covers this one.
    enable: widget.isOpen && (ModalRoute.of(context)?.isCurrent ?? true),
    onDragEntered: (_) => setState(() => _isHovering = true),
    onDragExited: (_) => setState(() => _isHovering = false),
    onDragDone: (details) => widget.intake.add(_read(details.files)),
    child: DecoratedBox(
      position: .foreground,
      decoration: BoxDecoration(
        borderRadius: .circular(12),
        border: _isHovering
            ? Border.all(color: context.colors.primary, width: 2)
            : null,
      ),
      child: Actions(
        actions: {
          PasteTextIntent: _PasteAction(
            (pasteText) => widget.intake.add(_paste(pasteText)),
          ),
        },
        child: widget.child,
      ),
    ),
  );
}

class _PasteAction extends Action<PasteTextIntent> {
  _PasteAction(this.onPaste);

  final void Function(VoidCallback pasteText) onPaste;

  @override
  void invoke(PasteTextIntent intent) {
    // The text field's own action; only available until this method returns.
    final textField = callingAction;
    onPaste(() => textField?.invoke(intent));
  }
}
