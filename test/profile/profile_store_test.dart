import 'package:flutter_test/flutter_test.dart';
import 'package:qing_space/core/theme/palette.dart';
import 'package:qing_space/features/profile/couple_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> preferences(Map<String, Object> values) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

void main() {
  test('reads what earlier versions stored', () async {
    final profile = ProfileStore(
      await preferences({
        'couple_p1_name': 'Ada',
        'couple_p1_bd_year': 0,
        'couple_p1_bd_month': 3,
        'couple_p1_bd_day': 15,
        'couple_p2_name': '',
        'couple_p2_lunar_bd_month': 12,
        'couple_p2_lunar_bd_day': 23,
        'couple_start_year': 2024,
        'couple_start_month': 12,
        'couple_start_day': 6,
      }),
    ).profile!;
    expect(profile.startDate, DateTime(2024, 12, 6));
    expect(profile.me.name, 'Ada');
    expect(profile.me.birthday, DateTime(2000, 3, 15));
    expect(profile.me.lunarBirthday, isNull);
    expect(profile.partner.birthday, isNull);
    expect(profile.partner.lunarBirthday, const LunarDate(12, 23));
  });

  test('is empty until there is a start date', () async {
    expect(
      ProfileStore(await preferences({'couple_p1_name': 'Ada'})).profile,
      isNull,
    );
  });

  test('keeps and clears what is saved', () async {
    final prefs = await preferences({});
    final store = ProfileStore(prefs);
    final start = DateTime(2024, 12, 6);
    await store.save(
      CoupleProfile(
        startDate: start,
        me: Person(
          name: 'Ada',
          birthday: DateTime(1999, 3, 15),
          lunarBirthday: const LunarDate(1, 2),
        ),
      ),
    );
    var reopened = ProfileStore(prefs).profile!;
    expect(reopened.me.birthday, DateTime(1999, 3, 15));
    expect(reopened.me.lunarBirthday, const LunarDate(1, 2));

    await store.save(CoupleProfile(startDate: start));
    reopened = ProfileStore(prefs).profile!;
    expect(reopened.me.birthday, isNull);
    expect(reopened.me.lunarBirthday, isNull);
  });

  test('the colour theme is stored by position', () async {
    final prefs = await preferences({'app_theme_mode': 5});
    expect(PaletteStore(prefs).palette, Palette.sakura);
    await PaletteStore(prefs).select(.forest);
    expect(prefs.getInt('app_theme_mode'), 1);
    expect(
      PaletteStore(await preferences({'app_theme_mode': 99})).palette,
      Palette.classic,
    );
  });
}
