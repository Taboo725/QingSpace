import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_clock.dart';
import 'core/l10n.dart';
import 'core/repo/content_repository.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/palette.dart';
import 'features/gallery/gallery_store.dart';
import 'features/home/home_page.dart';
import 'features/moments/moment_store.dart';
import 'features/posts/post_store.dart';
import 'features/profile/couple_profile.dart';
import 'features/profile/profile_page.dart';
import 'features/settings/settings_page.dart';
import 'features/update/update_service.dart';

/// Puts the app's parts together.
///
/// Whatever is shared between pages is created here, once, and looked up from
/// the widget tree; nothing is global.
class QingSpaceApp extends StatelessWidget {
  const QingSpaceApp({super.key, required this.prefs, this.repository});

  final SharedPreferences prefs;

  /// Replaces the real content repository in tests.
  final ContentRepository? repository;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AppClock()),
      ChangeNotifierProvider(create: (_) => PaletteStore(prefs)),
      ChangeNotifierProvider(create: (_) => ProfileStore(prefs)),
      ChangeNotifierProvider(
        create: (_) => repository ?? ContentRepository(prefs),
      ),
      ChangeNotifierProvider(create: (context) => PostStore(context.read())),
      ChangeNotifierProvider(create: (context) => MomentStore(context.read())),
      ChangeNotifierProvider(create: (context) => GalleryStore(context.read())),
      Provider(
        create: (_) => UpdateService(prefs),
        dispose: (_, service) => service.dispose(),
      ),
    ],
    child: Builder(
      builder: (context) => MaterialApp(
        onGenerateTitle: (context) => context.l10n.appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(context.watch<PaletteStore>().palette),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routes: {'/settings': (_) => const SettingsPage()},
        home: Selector<ProfileStore, bool>(
          selector: (_, store) => store.profile != null,
          builder: (_, isSetUp, _) =>
              isSetUp ? const HomePage() : const ProfilePage(isWelcome: true),
        ),
      ),
    ),
  );
}
