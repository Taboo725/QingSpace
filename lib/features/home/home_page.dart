import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_clock.dart';
import '../../core/l10n.dart';
import '../../core/repo/content_store.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../gallery/gallery_page.dart';
import '../gallery/gallery_store.dart';
import '../moments/moment_store.dart';
import '../moments/moments_page.dart';
import '../posts/post_store.dart';
import '../posts/posts_page.dart';
import '../update/update_dialog.dart';
import 'dashboard_page.dart';

/// The pages of the app. A new one needs an entry here and nothing else.
enum _Section {
  home(Icons.home_outlined, Icons.home_rounded, DashboardPage()),
  moments(
    Icons.chat_bubble_outline_rounded,
    Icons.chat_bubble_rounded,
    MomentsPage(),
  ),
  diaries(
    Icons.auto_stories_outlined,
    Icons.auto_stories_rounded,
    PostsPage(category: .diaries),
  ),
  letters(
    Icons.mail_outline_rounded,
    Icons.mail_rounded,
    PostsPage(category: .letters),
  ),
  gallery(
    Icons.photo_library_outlined,
    Icons.photo_library_rounded,
    GalleryPage(),
  ),

  /// Every post, whatever its category. Only shown in debug mode.
  allPosts(Icons.article_outlined, Icons.article_rounded, PostsPage());

  const _Section(this.icon, this.selectedIcon, this.page);

  final IconData icon;
  final IconData selectedIcon;
  final Widget page;

  String title(AppLocalizations l10n) => switch (this) {
    home => l10n.home,
    moments => l10n.moments,
    diaries => l10n.diaries,
    letters => l10n.letters,
    gallery => l10n.gallery,
    allPosts => l10n.allPosts,
  };

  /// The content the page shows, to be fetched again on a refresh.
  List<ContentStore<Object>> stores(BuildContext context) => switch (this) {
    home => [context.read<MomentStore>(), context.read<GalleryStore>()],
    moments => [context.read<MomentStore>()],
    gallery => [context.read<GalleryStore>()],
    diaries || letters || allPosts => [context.read<PostStore>()],
  };
}

/// The frame around the app's pages, with the navigation between them.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  _Section _current = .home;

  /// Pages are built on the first visit and then kept, scroll position and all.
  final _visited = {_Section.home};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => offerUpdate(context));
  }

  void _open(_Section section) => setState(() {
    _current = section;
    _visited.add(section);
  });

  void _refresh() {
    for (final store in _current.stores(context)) {
      store.refresh();
    }
  }

  void _openSettings() => Navigator.pushNamed(context, '/settings');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDebugging = context.watch<AppClock>().isDebugging;
    final sections = [
      for (final section in _Section.values)
        if (section != .allPosts || isDebugging) section,
    ];
    final current = sections.contains(_current) ? _current : _Section.home;
    final isCompact = context.isCompact;

    return Stack(
      children: [
        const Positioned.fill(child: _Backdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: Text(current.title(l10n)),
            actions: [
              if (isCompact)
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: l10n.settings,
                  onPressed: _openSettings,
                )
              else
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: l10n.refresh,
                  onPressed: _refresh,
                ),
              const SizedBox(width: 8),
            ],
          ),
          bottomNavigationBar: isCompact
              ? NavigationBar(
                  selectedIndex: sections.indexOf(current),
                  onDestinationSelected: (index) => _open(sections[index]),
                  destinations: [
                    for (final section in sections)
                      NavigationDestination(
                        icon: Icon(section.icon),
                        selectedIcon: Icon(section.selectedIcon),
                        label: section.title(l10n),
                      ),
                  ],
                )
              : null,
          body: Row(
            children: [
              if (!isCompact)
                NavigationRail(
                  selectedIndex: sections.indexOf(current),
                  onDestinationSelected: (index) => _open(sections[index]),
                  destinations: [
                    for (final section in sections)
                      NavigationRailDestination(
                        icon: Icon(section.icon),
                        selectedIcon: Icon(section.selectedIcon),
                        label: Text(section.title(l10n)),
                      ),
                  ],
                  scrollable: true, // for windows that are not very tall
                  trailingAtBottom: true,
                  trailing: Padding(
                    padding: const .only(bottom: 16),
                    child: IconButton(
                      icon: const Icon(Icons.settings_outlined),
                      tooltip: l10n.settings,
                      onPressed: _openSettings,
                    ),
                  ),
                ),
              Expanded(
                child: IndexedStack(
                  index: _Section.values.indexOf(current),
                  children: [
                    for (final section in _Section.values)
                      _visited.contains(section)
                          ? HeroMode(
                              // Photos only fly out of the page on show.
                              enabled: section == current,
                              child: section.page,
                            )
                          : const SizedBox.shrink(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Soft patches of the theme's colours behind the pages.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    final ColorScheme(:primary, :secondary, :secondaryContainer) =
        context.colors;
    Widget patch(double size, Color color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Stack(
        children: [
          Positioned(
            top: -180,
            left: -180,
            child: patch(720, primary.withValues(alpha: 0.08)),
          ),
          Positioned(
            bottom: -240,
            right: -180,
            child: patch(820, secondary.withValues(alpha: 0.12)),
          ),
          Positioned(
            top: 120,
            right: -160,
            child: patch(460, secondaryContainer.withValues(alpha: 0.4)),
          ),
        ],
      ),
    );
  }
}
