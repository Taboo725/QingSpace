import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import 'post.dart';

/// A post in a list: its date, title and summary.
class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post, required this.onTap});

  final Post post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: .stretch,
          children: [
            if (post.date case final date?) _DateRail(date),
            Expanded(
              child: Padding(
                padding: const .symmetric(horizontal: 20, vertical: 18),
                child: Column(
                  mainAxisAlignment: .center,
                  crossAxisAlignment: .start,
                  spacing: 6,
                  children: [
                    Text(post.title, style: context.texts.titleMedium),
                    if (post.abstract case final abstract?)
                      Text(
                        abstract,
                        maxLines: 2,
                        overflow: .ellipsis,
                        style: context.texts.bodySmall,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DateRail extends StatelessWidget {
  const _DateRail(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) => Container(
    width: 76,
    padding: const .symmetric(vertical: 14),
    color: context.colors.secondaryContainer.withValues(alpha: 0.6),
    child: Column(
      mainAxisAlignment: .center,
      children: [
        Text(
          '${date.day}',
          style: context.texts.headlineSmall?.copyWith(
            height: 1.2,
            fontWeight: .w900,
            color: context.colors.primary,
          ),
        ),
        Text(
          context.l10n.shortMonth(date),
          style: context.texts.labelMedium?.copyWith(fontWeight: .w700),
        ),
        Text(
          '${date.year}',
          style: context.texts.labelSmall?.copyWith(
            color: context.colors.outline,
            fontWeight: .w400,
            letterSpacing: 0,
          ),
        ),
      ],
    ),
  );
}
