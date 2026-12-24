import 'package:flutter_test/flutter_test.dart';
import 'package:qing_space/core/utils/dates.dart';
import 'package:qing_space/features/gallery/gallery_photo.dart';
import 'package:qing_space/features/home/anniversaries.dart';
import 'package:qing_space/features/home/memories.dart';
import 'package:qing_space/features/moments/moment.dart';
import 'package:qing_space/features/profile/couple_profile.dart';

/// The next anniversary of type [T] on [today].
T next<T extends Anniversary>(
  DateTime today, {
  DateTime? start,
  Person me = const Person(),
}) => upcomingAnniversaries(
  CoupleProfile(startDate: start ?? DateTime(2020, 6), me: me),
  today,
).whereType<T>().first;

void main() {
  test('come soonest first, and never in the past', () {
    final today = DateTime(2026, 1, 10, 23, 59);
    final dates = [
      for (final anniversary in upcomingAnniversaries(
        CoupleProfile(startDate: DateTime(2020, 6)),
        today,
      ))
        anniversary.date,
    ];
    expect(dates, [...dates]..sort());
    expect(today.daysUntil(dates.first), greaterThanOrEqualTo(0));
  });

  group('a birthday', () {
    final ada = Person(name: 'Ada', birthday: DateTime(1999, 3, 15));

    test('comes round next year once it has passed', () {
      expect(
        next<Birthday>(DateTime(2026, 6, 10), me: ada).date,
        DateTime(2027, 3, 15),
      );
    });

    test('is still today late in the evening', () {
      final today = DateTime(2026, 3, 15, 23, 30);
      expect(next<Birthday>(today, me: ada).date.isSameDayAs(today), isTrue);
    });
  });

  group('days together', () {
    DaysTogether hundred(DateTime today) => next(today, start: DateTime(2026));

    test('count the first day as day one', () {
      expect(hundred(DateTime(2026)).days, 100);
      expect(hundred(DateTime(2026)).date, DateTime(2026, 4, 10));
    });

    test('move on to the next hundred the day after', () {
      expect(hundred(DateTime(2026, 4, 10)).date, DateTime(2026, 4, 10));
      expect(hundred(DateTime(2026, 4, 11)).days, 200);
    });

    test('cope with a start that is yet to come', () {
      expect(hundred(DateTime(2025, 12, 1)).days, 100);
    });
  });

  group('years together', () {
    YearsTogether year(DateTime today) =>
        next(today, start: DateTime(2024, 12, 6));

    test('start one year in, not on the first day', () {
      expect(year(DateTime(2024, 12, 6)).date, DateTime(2025, 12, 6));
      expect(year(DateTime(2024, 12, 6)).years, 1);
    });

    test('are counted', () {
      expect(year(DateTime(2026, 12, 6)).years, 2);
      expect(year(DateTime(2026, 12, 7)).years, 3);
    });
  });

  group('a lunar date', () {
    test('falls on the right day', () {
      expect(next<Qixi>(DateTime(2026)).date, DateTime(2026, 8, 19));
    });

    test('on the 30th is kept in months that only have 29 days', () {
      // The twelfth lunar month of 2025 has 29 days, that of 2023 has 30.
      const newYearsEve = LunarDate(12, 30);
      expect(newYearsEve.nextFrom(DateTime(2025, 12)), DateTime(2026, 2, 16));
      expect(newYearsEve.nextFrom(DateTime(2023, 12)), DateTime(2024, 2, 9));
    });

    test('has its traditional name', () {
      expect(const LunarDate(12, 23).name, '腊月廿三');
      expect(const LunarDate(1, 1).name, '正月初一');
    });
  });

  test('calendar days are counted across daylight-saving changes', () {
    expect(DateTime(2026).daysUntil(DateTime(2027)), 365);
    expect(DateTime(2026, 3, 1, 23).daysUntil(DateTime(2026, 3, 2)), 1);
  });

  group('memories', () {
    final today = DateTime(2026, 5, 20);
    final sameDay = Moment(date: DateTime(2025, 5, 20), content: 'then');
    final other = GalleryPhoto(photo: 'a.jpg', date: DateTime(2025, 5, 19));
    const undated = GalleryPhoto(photo: 'b.jpg', caption: 'sea');

    test('prefer this day in earlier years', () {
      final memories = memoriesFor(today, [other, sameDay, undated]);
      expect(memories.single.record, sameDay);
      expect(memories.single.isOnThisDay, isTrue);
      expect(memories.single.text, 'then');
    });

    test('are anything at all otherwise', () {
      final fromToday = Moment(date: today, content: 'now');
      final memories = memoriesFor(today, [other, undated, fromToday]);
      expect(memories, hasLength(3));
      expect(memories.any((memory) => memory.isOnThisDay), isFalse);
      expect(memories[1].text, 'sea');
    });
  });
}
