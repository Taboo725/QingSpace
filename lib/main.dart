import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/app_info.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Twice the default: the gallery keeps many pictures on screen, and one that
  // has been evicted flashes while it is decoded again.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 200 << 20;

  // Only local state is loaded before the first frame. Whatever comes from the
  // network arrives later, so the app opens just as fast without one.
  final prefs = await SharedPreferences.getInstance();
  await AppInfo.load();
  runApp(QingSpaceApp(prefs: prefs));
}
