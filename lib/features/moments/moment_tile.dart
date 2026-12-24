import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_widgets.dart';
import '../../core/widgets/photo_viewer.dart';
import 'moment.dart';

/// One moment on the timeline: the day on the left, what happened on the right.
class MomentTile extends StatelessWidget {
  const MomentTile({
    super.key,
    required this.moment,
    required this.onEdit,
    required this.onDelete,
  });

  final Moment moment;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .fromLTRB(16, 8, 16, 16),
    child: Row(
      crossAxisAlignment: .start,
      children: [
        SizedBox(width: 60, child: _Day(moment.date)),
        Expanded(
          child: Card(
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                if (moment.photo case final photo?)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ViewablePhoto(photo, caption: moment.content),
                  ),
                Padding(
                  padding: const .fromLTRB(20, 16, 8, 4),
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      if (moment.content.isNotEmpty)
                        Padding(
                          padding: const .only(right: 12),
                          child: SelectableText(
                            moment.content,
                            style: context.texts.bodyLarge,
                          ),
                        ),
                      _buildFooter(context),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildFooter(BuildContext context) => Row(
    spacing: 10,
    children: [
      Text(
        TimeOfDay.fromDateTime(moment.date).format(context),
        style: context.texts.bodySmall,
      ),
      if (moment.mood case final mood?) Text(mood),
      const Spacer(),
      RecordMenu(onEdit: onEdit, onDelete: onDelete),
    ],
  );
}

class _Day extends StatelessWidget {
  const _Day(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        '${date.day}',
        style: context.texts.headlineSmall?.copyWith(
          height: 1.4,
          fontWeight: .w900,
          color: context.colors.primary,
        ),
      ),
      Text(
        context.l10n.weekday(date),
        style: context.texts.labelMedium?.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      ),
    ],
  );
}
