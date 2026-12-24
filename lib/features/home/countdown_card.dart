import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../profile/couple_profile.dart';
import 'anniversaries.dart';

/// What there is to look forward to next — or to celebrate, on the day itself —
/// and what comes after that.
class CountdownCard extends StatelessWidget {
  const CountdownCard({
    super.key,
    required this.anniversaries,
    required this.today,
  });

  /// Soonest first.
  final List<Anniversary> anniversaries;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final [next, following, ...] = anniversaries;
    final isToday = next.date.isSameDayAs(today);
    return Card(
      color: isToday ? context.colors.primary : null,
      child: Padding(
        padding: const .all(24),
        child: Column(
          spacing: 20,
          children: [
            if (isToday)
              _Celebration(
                next,
              ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack)
            else
              _Countdown(next, today: today),
            Text(
              context.l10n.nextUp(
                following.title(context.l10n),
                today.daysUntil(following.date),
              ),
              textAlign: .center,
              style: context.texts.bodySmall?.copyWith(
                color: isToday
                    ? context.colors.onPrimary.withValues(alpha: 0.8)
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown(this.anniversary, {required this.today});

  final Anniversary anniversary;
  final DateTime today;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 16,
    children: [
      CircleAvatar(
        radius: 26,
        backgroundColor: context.colors.secondaryContainer,
        foregroundColor: context.colors.primary,
        child: Icon(anniversary.icon),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: .start,
          spacing: 4,
          children: [
            Text(
              anniversary.title(context.l10n),
              style: context.texts.titleLarge,
            ),
            Text(
              anniversary.description(context.l10n),
              style: context.texts.bodySmall,
            ),
          ],
        ),
      ),
      Column(
        children: [
          Text(
            '${today.daysUntil(anniversary.date)}',
            style: context.texts.displaySmall?.copyWith(
              height: 1.1,
              fontWeight: .w700,
              color: context.colors.primary,
            ),
          ),
          Text(context.l10n.daysLeft, style: context.texts.bodySmall),
        ],
      ),
    ],
  );
}

class _Celebration extends StatelessWidget {
  const _Celebration(this.anniversary);

  final Anniversary anniversary;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onPrimary;
    return Column(
      spacing: 12,
      children: [
        Icon(anniversary.icon, size: 44, color: color),
        Text(
          anniversary.title(context.l10n),
          textAlign: .center,
          style: context.texts.headlineSmall?.copyWith(
            color: color,
            fontWeight: .w900,
          ),
        ),
        Text(
          anniversary.greeting(context.l10n),
          textAlign: .center,
          style: context.texts.bodyLarge?.copyWith(color: color),
        ),
      ],
    );
  }
}

/// How each kind of anniversary looks and reads.
extension on Anniversary {
  IconData get icon => switch (this) {
    Birthday() => Icons.cake_outlined,
    ValentinesDay() || Qixi() => Icons.favorite_border_rounded,
    DaysTogether() || YearsTogether() => Icons.auto_awesome_outlined,
  };

  String title(AppLocalizations l10n) => switch (this) {
    Birthday(person: Person(name: ''), lunar: null) => l10n.birthday,
    Birthday(person: Person(name: '')) => l10n.lunarBirthday,
    Birthday(:final person, lunar: null) => l10n.birthdayOf(person.name),
    Birthday(:final person) => l10n.lunarBirthdayOf(person.name),
    ValentinesDay() => l10n.valentinesDay,
    Qixi() => l10n.qixi,
    DaysTogether(:final days) => l10n.daysTogether(days),
    YearsTogether(:final years) => l10n.yearsTogether(years),
  };

  String description(AppLocalizations l10n) => switch (this) {
    Birthday(:final lunar?) =>
      '${l10n.date(date)}  ·  ${l10n.lunarDate(lunar.name)}',
    Qixi() => '${l10n.date(date)}  ·  ${l10n.lunarDate(Qixi.lunarDate.name)}',
    _ => l10n.date(date),
  };

  String greeting(AppLocalizations l10n) => switch (this) {
    Birthday() => l10n.greetingBirthday,
    ValentinesDay() || Qixi() => l10n.greetingLove,
    DaysTogether() || YearsTogether() => l10n.greetingTogether,
  };
}
