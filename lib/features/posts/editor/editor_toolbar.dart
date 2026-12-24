import 'package:flutter/material.dart';

import '../../../core/l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/layout.dart';
import '../post_markup.dart';
import 'markdown_controller.dart';

/// Formatting tools for the post being written, and how long it is so far.
class EditorToolbar extends StatelessWidget {
  const EditorToolbar({
    super.key,
    required this.controller,
    required this.undoController,
    required this.onAddImages,
  });

  final MarkdownController controller;
  final UndoHistoryController undoController;
  final VoidCallback onAddImages;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget block(BlockStyle style, IconData icon, String label) => IconButton(
      icon: Icon(icon),
      tooltip: label,
      onPressed: () => controller.toggleBlock(style),
    );
    Widget inline(InlineStyle style, IconData icon, String label) => IconButton(
      icon: Icon(icon),
      tooltip: label,
      onPressed: () => controller.toggleInline(style),
    );
    const gap = SizedBox(height: 20, child: VerticalDivider(width: 17));

    return Material(
      color: context.colors.surface,
      child: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Theme.of(context).dividerTheme.color!),
            ),
          ),
          child: ContentColumn(
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: .horizontal,
                    padding: const .symmetric(horizontal: 8, vertical: 4),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          tooltip: l10n.addImages,
                          color: context.colors.primary,
                          onPressed: onAddImages,
                        ),
                        gap,
                        block(
                          .heading,
                          Icons.title_rounded,
                          l10n.formatHeading,
                        ),
                        inline(
                          .bold,
                          Icons.format_bold_rounded,
                          l10n.formatBold,
                        ),
                        inline(
                          .italic,
                          Icons.format_italic_rounded,
                          l10n.formatItalic,
                        ),
                        inline(
                          .strikethrough,
                          Icons.format_strikethrough_rounded,
                          l10n.formatStrikethrough,
                        ),
                        gap,
                        block(
                          .quote,
                          Icons.format_quote_rounded,
                          l10n.formatQuote,
                        ),
                        block(
                          .bullets,
                          Icons.format_list_bulleted_rounded,
                          l10n.formatBullets,
                        ),
                        block(
                          .numbers,
                          Icons.format_list_numbered_rounded,
                          l10n.formatNumbers,
                        ),
                        gap,
                        _UndoButtons(undoController),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const .symmetric(horizontal: 16),
                  child: ValueListenableBuilder(
                    valueListenable: controller,
                    builder: (context, _, _) => Text(
                      l10n.wordCount(countWords(controller.text)),
                      style: context.texts.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UndoButtons extends StatelessWidget {
  const _UndoButtons(this.controller);

  final UndoHistoryController controller;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, history, _) => Row(
      children: [
        IconButton(
          icon: const Icon(Icons.undo_rounded),
          tooltip: context.l10n.undo,
          onPressed: history.canUndo ? controller.undo : null,
        ),
        IconButton(
          icon: const Icon(Icons.redo_rounded),
          tooltip: context.l10n.redo,
          onPressed: history.canRedo ? controller.redo : null,
        ),
      ],
    ),
  );
}
