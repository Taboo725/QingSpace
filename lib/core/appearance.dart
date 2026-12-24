import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme/palette.dart';

/// The languages to choose from.
///
/// Each has the name its speakers give it, so that it can be found by someone
/// who does not understand the one in use.
enum Language {
  /// Whatever the device is set to.
  system(null, null),
  chinese(Locale('zh'), '中文'),
  english(Locale('en'), 'English');

  const Language(this.locale, this.label);

  final Locale? locale;
  final String? label;
}

/// The look and the language of the app, as chosen in the settings.
class AppearanceStore extends ChangeNotifier {
  AppearanceStore(this._prefs);

  static const _paletteKey = 'app_theme_mode';
  static const _languageKey = 'app_language';

  final SharedPreferences _prefs;

  Palette get palette =>
      Palette.values.elementAtOrNull(_prefs.getInt(_paletteKey) ?? 0) ??
      .classic;
  set palette(Palette value) {
    _prefs.setInt(_paletteKey, value.index);
    notifyListeners();
  }

  Language get language =>
      Language.values.asNameMap()[_prefs.getString(_languageKey)] ?? .system;
  set language(Language value) {
    _prefs.setString(_languageKey, value.name);
    notifyListeners();
  }
}
