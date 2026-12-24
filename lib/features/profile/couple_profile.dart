import 'package:flutter/foundation.dart';
import 'package:lunar/calendar/Lunar.dart';
import 'package:lunar/calendar/LunarMonth.dart';
import 'package:lunar/calendar/util/LunarUtil.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A day of the Chinese lunar calendar that comes round every year.
@immutable
class LunarDate {
  const LunarDate(this.month, this.day);

  static const monthsPerYear = 12;
  static const daysPerMonth = 30;

  final int month;
  final int day;

  /// `腊月`
  static String monthName(int month) => '${LunarUtil.MONTH[month]}月';

  /// `廿三`
  static String dayName(int day) => LunarUtil.DAY[day];

  String get name => '${monthName(month)}${dayName(day)}';

  /// The first time it comes round on or after [day].
  DateTime nextFrom(DateTime day) {
    for (var year = Lunar.fromDate(day).getYear(); ; year++) {
      final date = _inYear(year);
      if (!date.isBefore(day)) return date;
    }
  }

  /// A lunar month has 29 or 30 days, and which one it is differs from year to
  /// year. The 30th is kept on the last day of a month that lacks one.
  DateTime _inYear(int year) {
    final length = LunarMonth.fromYm(year, month)!.getDayCount();
    final solar = Lunar.fromYmd(
      year,
      month,
      day > length ? length : day,
    ).getSolar();
    return DateTime(solar.getYear(), solar.getMonth(), solar.getDay());
  }

  @override
  bool operator ==(Object other) =>
      other is LunarDate && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(month, day);
}

@immutable
class Person {
  const Person({this.name = '', this.birthday, this.lunarBirthday});

  final String name;
  final DateTime? birthday;
  final LunarDate? lunarBirthday;
}

/// Who the app is for, and since when.
@immutable
class CoupleProfile {
  const CoupleProfile({
    required this.startDate,
    this.me = const Person(),
    this.partner = const Person(),
  });

  final DateTime startDate;
  final Person me;
  final Person partner;
}

/// Keeps the [CoupleProfile] in local settings.
class ProfileStore extends ChangeNotifier {
  ProfileStore(this._prefs) {
    if (_readDate('couple_start') case final startDate?) {
      _profile = CoupleProfile(
        startDate: startDate,
        me: _readPerson('couple_p1'),
        partner: _readPerson('couple_p2'),
      );
    }
  }

  final SharedPreferences _prefs;
  CoupleProfile? _profile;

  /// Null until the user has filled it in.
  CoupleProfile? get profile => _profile;

  Future<void> save(CoupleProfile profile) async {
    _profile = profile;
    notifyListeners();
    await _writeDate('couple_start', profile.startDate);
    await _writePerson('couple_p1', profile.me);
    await _writePerson('couple_p2', profile.partner);
  }

  // Dates are stored as one number per component, with 0 for "not set".

  Person _readPerson(String key) {
    final lunarMonth = _prefs.getInt('${key}_lunar_bd_month') ?? 0;
    final lunarDay = _prefs.getInt('${key}_lunar_bd_day') ?? 0;
    return Person(
      name: _prefs.getString('${key}_name') ?? '',
      birthday: _readDate('${key}_bd'),
      lunarBirthday: lunarMonth > 0 && lunarDay > 0
          ? LunarDate(lunarMonth, lunarDay)
          : null,
    );
  }

  Future<void> _writePerson(String key, Person person) async {
    await _prefs.setString('${key}_name', person.name);
    await _writeDate('${key}_bd', person.birthday);
    await _prefs.setInt(
      '${key}_lunar_bd_month',
      person.lunarBirthday?.month ?? 0,
    );
    await _prefs.setInt('${key}_lunar_bd_day', person.lunarBirthday?.day ?? 0);
  }

  DateTime? _readDate(String key) {
    final month = _prefs.getInt('${key}_month') ?? 0;
    final day = _prefs.getInt('${key}_day') ?? 0;
    if (month == 0 || day == 0) return null;
    // Early versions did not ask for the year of birth.
    final year = _prefs.getInt('${key}_year') ?? 0;
    return DateTime(year > 0 ? year : 2000, month, day);
  }

  Future<void> _writeDate(String key, DateTime? date) async {
    await _prefs.setInt('${key}_year', date?.year ?? 0);
    await _prefs.setInt('${key}_month', date?.month ?? 0);
    await _prefs.setInt('${key}_day', date?.day ?? 0);
  }
}
