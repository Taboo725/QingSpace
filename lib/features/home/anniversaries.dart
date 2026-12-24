import 'package:flutter/foundation.dart';

import '../../core/utils/dates.dart';
import '../profile/couple_profile.dart';

/// Something to look forward to.
@immutable
sealed class Anniversary {
  const Anniversary(this.date);

  /// The next day it falls on.
  final DateTime date;
}

class Birthday extends Anniversary {
  const Birthday(super.date, this.person, {this.lunar});

  final Person person;

  /// Set when this is the birthday by the lunar calendar.
  final LunarDate? lunar;
}

class ValentinesDay extends Anniversary {
  const ValentinesDay(super.date);
}

/// 七夕, the lunar calendar's day for lovers.
class Qixi extends Anniversary {
  const Qixi(super.date);

  static const lunarDate = LunarDate(7, 7);
}

/// A round number of days together, counting the first day as day one.
class DaysTogether extends Anniversary {
  const DaysTogether(super.date, this.days);

  final int days;
}

class YearsTogether extends Anniversary {
  const YearsTogether(super.date, this.years);

  final int years;
}

/// Everything there is to celebrate from [today] on, soonest first.
List<Anniversary> upcomingAnniversaries(CoupleProfile profile, DateTime today) {
  final from = today.dateOnly;
  final start = profile.startDate.dateOnly;

  // The day it all began is not an anniversary of itself yet.
  final firstYear = DateTime(start.year + 1, start.month, start.day);
  final yearly = _nextYearly(start, firstYear.isAfter(from) ? firstYear : from);

  final daysSoFar = start.daysUntil(from) + 1;
  final hundreds = daysSoFar <= 0 ? 100 : (daysSoFar / 100).ceil() * 100;

  return [
    for (final person in [profile.me, profile.partner]) ...[
      if (person.birthday case final birthday?)
        Birthday(_nextYearly(birthday, from), person),
      if (person.lunarBirthday case final lunar?)
        Birthday(lunar.nextFrom(from), person, lunar: lunar),
    ],
    ValentinesDay(_nextYearly(DateTime(2000, 2, 14), from)),
    Qixi(Qixi.lunarDate.nextFrom(from)),
    DaysTogether(
      DateTime(start.year, start.month, start.day + hundreds - 1),
      hundreds,
    ),
    YearsTogether(yearly, yearly.year - start.year),
  ]..sort((a, b) => a.date.compareTo(b.date));
}

/// The first day on or after [from] with the month and day of [date].
DateTime _nextYearly(DateTime date, DateTime from) {
  final thisYear = DateTime(from.year, date.month, date.day);
  return thisYear.isBefore(from)
      ? DateTime(from.year + 1, date.month, date.day)
      : thisYear;
}
