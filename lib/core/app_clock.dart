import 'package:flutter/foundation.dart';

/// Tells the app what day it is.
///
/// Always ask here rather than [DateTime.now]. In debug mode the date can be
/// overridden, which is how countdowns and "on this day" are tried out without
/// waiting for the day to come.
class AppClock extends ChangeNotifier {
  bool _isDebugging = false;
  DateTime? _overrideDate;

  DateTime get now => (_isDebugging ? _overrideDate : null) ?? DateTime.now();

  /// Whether debug mode is on. It also adds a page listing every post.
  bool get isDebugging => _isDebugging;
  set isDebugging(bool value) {
    _isDebugging = value;
    notifyListeners();
  }

  /// The date to pretend it is while debugging, or null for the real one.
  DateTime? get overrideDate => _overrideDate;
  set overrideDate(DateTime? value) {
    _overrideDate = value;
    notifyListeners();
  }
}
