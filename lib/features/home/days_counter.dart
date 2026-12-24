import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';

/// How many days it has been, with the first one counting as day one.
class DaysCounter extends StatelessWidget {
  const DaysCounter({super.key, required this.startDate, required this.today});

  final DateTime startDate;
  final DateTime today;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .symmetric(vertical: 32, horizontal: 24),
    child: Column(
      spacing: 14,
      children: [
        Text(context.l10n.togetherFor, style: context.texts.bodyMedium),
        Row(
          mainAxisAlignment: .center,
          crossAxisAlignment: .baseline,
          textBaseline: .alphabetic,
          spacing: 10,
          children: [
            Text(
              '${startDate.daysUntil(today) + 1}',
              style: context.texts.displayLarge,
            ).animate().scale(
              duration: 700.ms,
              curve: Curves.easeOutBack,
              begin: const Offset(0.7, 0.7),
            ),
            Text(context.l10n.days, style: context.texts.titleMedium),
          ],
        ),
        Text(
          context.l10n.since(context.l10n.date(startDate)),
          style: context.texts.bodySmall,
        ),
      ],
    ),
  ).animate().fadeIn(duration: 500.ms);
}
