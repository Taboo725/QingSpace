import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:qing_space/app.dart';
import 'package:qing_space/core/app_info.dart';
import 'package:qing_space/core/repo/content_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_hosts.dart';

const profileSettings = {
  'couple_p1_name': 'Ada',
  'couple_p2_name': '小满',
  'couple_start_year': 2024,
  'couple_start_month': 12,
  'couple_start_day': 6,
};

/// Starts the whole app on [hosts].
///
/// Checking for updates is off, as it goes to the network by itself.
Future<ContentRepository> pumpApp(
  WidgetTester tester,
  FakeHosts hosts, {
  Map<String, Object> settings = const {...githubSettings, ...profileSettings},
  Size size = const Size(1000, 800),
  Locale locale = const Locale('zh'),
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  // Outlives a test, and would show it the pictures of the one before.
  PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();

  PackageInfo.setMockInitialValues(
    appName: 'QingSpace',
    packageName: 'com.qingspace.app',
    version: '1.1.0',
    buildNumber: '5',
    buildSignature: '',
  );
  await AppInfo.load();
  final repo = await openRepository(
    hosts,
    settings: {'update_auto_check': false, ...settings},
  );
  await tester.pumpWidget(
    QingSpaceApp(
      prefs: await SharedPreferences.getInstance(),
      repository: repo,
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Lets work outside the test's fake time get done, such as decoding images.
Future<void> settleImages(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool control = false,
}) async {
  if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// Presses Ctrl+V and gives the platform time to answer.
Future<void> paste(WidgetTester tester) async {
  await tester.runAsync(() async {
    await press(tester, LogicalKeyboardKey.keyV, control: true);
    await Future<void>.delayed(const Duration(milliseconds: 150));
  });
  await settleImages(tester);
}

/// Presses the save button, and waits until the page is done with it.
Future<void> save(WidgetTester tester, [String label = 'Save']) async {
  await tester.tap(find.text(label));
  await tester.pump();
  // Pictures are read and written outside the test's fake time. Until that is
  // done there is a progress bar, which never settles.
  final progress = find.byType(LinearProgressIndicator);
  for (var i = 0; i < 100 && progress.evaluate().isNotEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}
