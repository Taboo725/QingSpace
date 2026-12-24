import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n.dart';
import '../../../core/repo/local_image.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/image_inbox.dart';
import '../../../core/widgets/photo_field.dart';
import '../../../core/widgets/photo_viewer.dart';
import '../../../core/widgets/repo_image.dart';
import '../post_markup.dart';
import '../post_typography.dart';
import 'inline_image.dart';
import 'live_markdown.dart';
import 'markdown_controller.dart';

/// The body of a post, being written.
///
/// A picture in it is selected with a tap, which also brings up its tools.
class MarkdownField extends StatefulWidget {
  const MarkdownField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.undoController,
    required this.intake,
    required this.hint,
  });

  final MarkdownController controller;
  final FocusNode focusNode;
  final UndoHistoryController undoController;

  /// Takes the pictures that the on-screen keyboard sends.
  final ImageIntake intake;
  final String hint;

  @override
  State<MarkdownField> createState() => _MarkdownFieldState();
}

class _MarkdownFieldState extends State<MarkdownField> {
  MarkdownController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.imageBuilder = _buildImage;
    widget.focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _onFocusChanged() => _controller.isEditing = widget.focusNode.hasFocus;

  Widget _buildImage(
    InlineImage image,
    int offset, {
    required bool isSelected,
  }) => _EditableFigure(
    image: image,
    isSelected: isSelected,
    onSelect: () {
      widget.focusNode.requestFocus();
      _controller.selectImage(offset);
    },
    onEditCaption: () => _editCaption(image, offset),
    onRemove: () => _controller.removeImage(offset),
  );

  Future<void> _editCaption(InlineImage image, int offset) async {
    final caption = await showDialog<String>(
      context: context,
      builder: (_) => _CaptionDialog(image.alt),
    );
    if (caption != null && mounted) {
      _controller.replaceImage(offset, image.withAlt(caption));
    }
  }

  /// Runs the text field's own way of copying or cutting, then puts the
  /// pictures in the selection on the clipboard as Markdown.
  void _copy(VoidCallback copyText) {
    final markdown = _controller.selectedMarkdown;
    copyText();
    if (markdown.isNotEmpty) Clipboard.setData(ClipboardData(text: markdown));
  }

  Widget _buildContextMenu(BuildContext context, EditableTextState field) =>
      AdaptiveTextSelectionToolbar.buttonItems(
        anchors: field.contextMenuAnchors,
        buttonItems: [
          for (final item in field.contextMenuButtonItems)
            switch (item.type) {
              .copy ||
              .cut => item.copyWith(onPressed: () => _copy(item.onPressed!)),
              _ => item,
            },
        ],
      );

  @override
  Widget build(BuildContext context) => Actions(
    actions: {CopySelectionTextIntent: _CopyAction(_copy)},
    child: TextField(
      controller: _controller,
      focusNode: widget.focusNode,
      undoController: widget.undoController,
      maxLines: null,
      style: PostTypography.of(context).body,
      // Lines have to be free to grow around headings and pictures.
      strutStyle: StrutStyle.disabled,
      scrollPhysics: const NeverScrollableScrollPhysics(),
      inputFormatters: [_ListContinuation()],
      contextMenuBuilder: _buildContextMenu,
      contentInsertionConfiguration: ContentInsertionConfiguration(
        onContentInserted: (content) => widget.intake.add(
          LocalImage.fromBytes(
            content.data ?? Uint8List(0),
          ).then((image) => [?image]),
        ),
      ),
      decoration: InputDecoration.collapsed(hintText: widget.hint),
    ),
  );
}

class _CopyAction extends Action<CopySelectionTextIntent> {
  _CopyAction(this.onCopy);

  final void Function(VoidCallback copyText) onCopy;

  @override
  void invoke(CopySelectionTextIntent intent) =>
      onCopy(() => callingAction?.invoke(intent));
}

/// Starts the next item when Enter is pressed in a list, and ends the list
/// when it is pressed on an empty item.
class _ListContinuation extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final caret = newValue.selection.baseOffset;
    final isEnter =
        caret > 0 &&
        newValue.selection.isCollapsed &&
        newValue.text.length == oldValue.text.length + 1 &&
        caret == oldValue.selection.baseOffset + 1 &&
        newValue.text[caret - 1] == '\n';
    if (!isEnter) return newValue;

    final line = newValue.text.substring(0, caret - 1).split('\n').last;
    final marker = listMarker.firstMatch(line);
    if (marker == null) return newValue;
    if (marker.end == line.length) {
      return newValue.replaced(
        TextRange(start: caret - 1 - line.length, end: caret),
        '',
      );
    }
    final number = int.tryParse(marker[1] ?? '');
    return newValue.replaced(
      TextRange.collapsed(caret),
      number == null ? marker[0]! : '${number + 1}${marker[2]} ',
    );
  }
}

/// A picture in the text, with tools on it while it is selected.
class _EditableFigure extends StatelessWidget {
  const _EditableFigure({
    required this.image,
    required this.isSelected,
    required this.onSelect,
    required this.onEditCaption,
    required this.onRemove,
  });

  final InlineImage image;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onEditCaption;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    // Hides the text selection behind it, which is slightly larger. The frame
    // already says that it is selected.
    decoration: BoxDecoration(
      color: context.colors.surface,
      boxShadow: [BoxShadow(color: context.colors.surface, spreadRadius: 4)],
    ),
    child: MouseRegion(
      cursor: SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onSelect,
        child: PostFigure(
          caption: image.alt,
          image: Stack(
            alignment: .topRight,
            children: [
              if (image.picked case final picked?)
                Image.memory(picked.bytes, cacheWidth: largePhotoWidth)
              else
                RepoImage(
                  ImageMarkup.pathOf(image.reference!),
                  decodeWidth: largePhotoWidth,
                  expand: false,
                ),
              if (isSelected) ...[
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: .circular(12),
                        border: Border.all(
                          color: context.colors.primary,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const .all(10),
                  child: Row(
                    mainAxisSize: .min,
                    spacing: 8,
                    children: [
                      OverlayButton(
                        icon: Icons.short_text_rounded,
                        tooltip: context.l10n.imageCaption,
                        onPressed: onEditCaption,
                      ),
                      OverlayButton(
                        icon: Icons.delete_outline_rounded,
                        tooltip: context.l10n.removeImage,
                        onPressed: onRemove,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class _CaptionDialog extends StatefulWidget {
  const _CaptionDialog(this.caption);

  final String caption;

  @override
  State<_CaptionDialog> createState() => _CaptionDialogState();
}

class _CaptionDialogState extends State<_CaptionDialog> {
  late final _controller = TextEditingController(text: widget.caption);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Brackets would end the Markdown alt text early.
  void _submit() => Navigator.pop(
    context,
    _controller.text.replaceAll(RegExp(r'[\[\]\n]'), ' ').trim(),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.imageCaption),
    content: TextField(
      controller: _controller,
      autofocus: true,
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(hintText: context.l10n.imageCaptionHint),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(onPressed: _submit, child: Text(context.l10n.done)),
    ],
  );
}
