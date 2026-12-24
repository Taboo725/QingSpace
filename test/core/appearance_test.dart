import 'package:flutter_test/flutter_test.dart';
import 'package:qing_space/core/appearance.dart';
import 'package:qing_space/core/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppearanceStore> open([Map<String, Object> settings = const {}]) async {
  SharedPreferences.setMockInitialValues(settings);
  return AppearanceStore(await SharedPreferences.getInstance());
}

void main() {
  test('starts out classic, in the language of the device', () async {
    final store = await open();
    expect(store.palette, Palette.classic);
    expect(store.language, Language.system);
    expect(store.language.locale, isNull);
  });

  test('is kept', () async {
    var notifications = 0;
    final store = await open()
      ..addListener(() => notifications++);
    store
      ..palette = .forest
      ..language = .english;
    expect(notifications, 2);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('app_theme_mode'), 1, reason: 'stored by position');
    expect(AppearanceStore(prefs).palette, Palette.forest);
    expect(AppearanceStore(prefs).language, Language.english);
  });

  test('does not mind choices it does not know', () async {
    final store = await open({'app_theme_mode': 99, 'app_language': 'klingon'});
    expect(store.palette, Palette.classic);
    expect(store.language, Language.system);
  });
}
