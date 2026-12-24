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
final _loose = RegExp(
  r'(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T]+(\d{1,2}):(\d{1,2})(?::(\d{1,2}))?)?',
);

/// Reads a date out of [value], or returns null when it holds none.
///
/// Content files are also written by hand, so on top of ISO 8601 this accepts
/// unpadded numbers (`2025-4-9 8:05`) and surrounding text.
DateTime? parseDate(Object? value) {
  if (value is DateTime) return value;
  if (value == null) return null;
  final text = value.toString();
  if (DateTime.tryParse(text) case final parsed?) return parsed.toLocal();

  final match = _loose.firstMatch(text);
  if (match == null) return null;
  int part(int group) => int.parse(match.group(group) ?? '0');
  return DateTime(part(1), part(2), part(3), part(4), part(5), part(6));
}
