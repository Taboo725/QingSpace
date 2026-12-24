import 'package:intl/intl.dart';

/// Calendar-day arithmetic and the date formats used in content files.
extension CalendarDay on DateTime {
  /// Midnight at the start of this day.
  DateTime get dateOnly => DateTime(year, month, day);

  /// Whole calendar days from this one to [other].
  ///
  /// Counted in UTC, where every day is 24 hours long: across a daylight-saving
  /// change, local midnights are not a whole number of days apart.
  int daysUntil(DateTime other) => DateTime.utc(
    other.year,
    other.month,
    other.day,
  ).difference(DateTime.utc(year, month, day)).inDays;

  bool isSameDayAs(DateTime other) =>
      year == other.year && month == other.month && day == other.day;

  /// `2025-04-29`
  String get isoDay => _isoDay.format(this);

  /// `2025-04-29 14:02:50`, which YAML reads without quotes.
  String get isoSecond => _isoSecond.format(this);
}

final _isoDay = DateFormat('yyyy-MM-dd');
final _isoSecond = DateFormat('yyyy-MM-dd HH:mm:ss');

/// Reads the date in [value], or returns null when it holds none.
DateTime? parseDate(Object? value) =>
    DateTime.tryParse('${value ?? ''}')?.toLocal();
