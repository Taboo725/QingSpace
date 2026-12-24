import 'package:flutter/material.dart';

import '../l10n.dart';
import '../theme/app_theme.dart';
import 'layout.dart';

/// The line above a list: how much there is, and ways to look at it.
class ListHeader extends StatelessWidget {
  const ListHeader({super.key, required this.summary, required this.actions});

  final String summary;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: .fromLTRB(24, context.isCompact ? 0 : 8, 16, 0),
    child: IconTheme.merge(
      data: IconThemeData(color: context.colors.onSurfaceVariant),
      child: Row(
        children: [
          Expanded(child: Text(summary, style: context.texts.bodySmall)),
          ...actions,
        ],
      ),
    ),
  );
}

/// The "more" menu on something that can be edited and deleted.
class RecordMenu extends StatelessWidget {
  const RecordMenu({
    super.key,
    required this.onEdit,
    required this.onDelete,
    this.iconColor,
  });

  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    icon: Icon(
      Icons.more_horiz_rounded,
      color: iconColor ?? context.colors.outline,
    ),
    onSelected: (action) => action(),
    itemBuilder: (context) => [
      PopupMenuItem(
        value: onEdit,
        child: _MenuLabel(Icons.edit_outlined, context.l10n.edit),
      ),
      PopupMenuItem(
        value: onDelete,
        child: _MenuLabel(
          Icons.delete_outline_rounded,
          context.l10n.delete,
          color: context.colors.error,
        ),
      ),
    ],
  );
}

class _MenuLabel extends StatelessWidget {
  const _MenuLabel(this.icon, this.text, {this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Icon(icon, size: 20, color: color),
      Text(text, style: TextStyle(color: color)),
    ],
  );
}
