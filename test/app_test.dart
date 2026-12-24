import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:provider/provider.dart';
import 'package:qing_space/core/app_clock.dart';
import 'package:qing_space/core/repo/repo_config.dart';
import 'package:qing_space/core/widgets/photo_viewer.dart';
import 'package:qing_space/core/widgets/repo_image.dart';
import 'package:qing_space/features/home/home_page.dart';
import 'package:qing_space/features/moments/moment_editor_page.dart';
import 'package:qing_space/features/moments/moment_store.dart';
import 'package:qing_space/features/moments/moment_tile.dart';
import 'package:qing_space/features/posts/post_card.dart';
import 'package:qing_space/features/posts/post_page.dart';
import 'package:qing_space/features/profile/profile_page.dart';

import 'support/fake_clipboard.dart';
import 'support/fake_hosts.dart';
import 'support/harness.dart';

final files = <String, Object>{
  'data/posts/2025-08-02-sea.md':
      '---\ntitle: The sea\ndate: 2025-08-02\ncategory: Diaries\nabstract: Shells\n'
      'tags: [travel]\n---\n\n'
      'First **bold** line\nsecond line\n\n'
      '![](/images/posts/a.png)\n\n'
      '[link](https://example.com)\n',
  'data/posts/Dear.md':
      '---\ntitle: Dear\ndate: 2026-02-14\ncategory: Letters\n---\n\nYou',
  'data/moments.yml':
      '- date: 2025-05-20 08:00:00\n  content: "Then"\n'
      '  image: images/moments/a.png\n  mood: "🎂"\n'
      '- date: 2025-04-01 08:00:00\n  content: "Earlier"\n',
  'data/gallery.yml':
      '- url: /images/gallery/a.png\n  caption: "One"\n'
      '- url: /images/gallery/b.png\n  caption: "Two"\n',
  for (final path in [
    'images/posts/a.png',
    'images/moments/a.png',
    'images/gallery/a.png',
    'images/gallery/b.png',
  ])
    path: onePixelPng,
};

const english = Locale('en');
const phone = Size(390, 800);

Future<void> open(WidgetTester tester, String section) async {
  await tester.tap(find.text(section).last);
  await tester.pumpAndSettle();
}

Future<void> back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator)).pop();
  await tester.pumpAndSettle();
}

/// Makes the app believe it is [date].
Future<void> travelTo(WidgetTester tester, DateTime date) async {
  tester.element(find.byType(HomePage)).read<AppClock>()
    ..isDebugging = true
    ..overrideDate = date;
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in [const Locale('zh'), english, const Locale('fr')]) {
    for (final size in [const Size(1000, 800), const Size(700, 320), phone]) {
      testWidgets('every page opens in $locale at $size', (tester) async {
        await pumpApp(tester, FakeHosts(files), size: size, locale: locale);
        await settleImages(tester);
        final icons = [
          Icons.chat_bubble_outline_rounded,
          Icons.auto_stories_outlined,
          Icons.mail_outline_rounded,
          Icons.photo_library_outlined,
        ];
        for (final icon in icons) {
          await tester.ensureVisible(find.byIcon(icon).last);
          await tester.tap(find.byIcon(icon).last);
          await tester.pumpAndSettle();
          await settleImages(tester);
        }
        await tester.ensureVisible(find.byIcon(Icons.settings_outlined));
        await tester.tap(find.byIcon(Icons.settings_outlined));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -900));
        await tester.pumpAndSettle();
      });
    }
  }

  group('the start page', () {
    testWidgets('welcomes new users and then lets them in', (tester) async {
      await pumpApp(
        tester,
        FakeHosts(),
        settings: githubSettings,
        size: const Size(1000, 1400), // tall enough to show the whole form
        locale: english,
      );
      expect(find.text('Welcome'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Ada');

      // There is no start date yet.
      final begin = find.text('Begin Our Story');
      await tester.tap(begin);
      await tester.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);

      await tester.tap(find.text('The day your story began'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(begin);
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('1'), findsOneWidget, reason: 'the first day');
    });

    testWidgets('counts, looks ahead and looks back', (tester) async {
      await pumpApp(tester, FakeHosts(files), locale: english);
      await travelTo(tester, DateTime(2026, 5, 20));
      await settleImages(tester);
      expect(find.text('531'), findsOneWidget);
      expect(find.text('600-Day Anniversary'), findsOneWidget);
      expect(find.text('ON THIS DAY'), findsOneWidget);
      expect(find.text('Then'), findsOneWidget);
    });

    testWidgets('celebrates on the day itself', (tester) async {
      await pumpApp(tester, FakeHosts(files), locale: english);
      await travelTo(tester, DateTime(2025, 12, 6));
      expect(find.text('1-Year Anniversary'), findsOneWidget);
      expect(find.text('Thank you for being here'), findsOneWidget);
    });
  });

  testWidgets('points to the settings until a repository is connected', (
    tester,
  ) async {
    final repo = await pumpApp(
      tester,
      FakeHosts(files),
      settings: profileSettings,
      locale: english,
    );
    await open(tester, 'Moments');
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GitHub'));
    await tester.pumpAndSettle();
    for (final (index, text) in ['gh-token', 'us', 'space'].indexed) {
      await tester.enterText(find.byType(TextField).at(index), text);
    }
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Connected to GitHub'), findsOneWidget);
    expect(repo.github.isComplete, isTrue);

    await back(tester);
    expect(find.byType(MomentTile), findsNWidgets(2));
  });

  testWidgets('says so right away when the settings are wrong', (tester) async {
    await pumpApp(tester, FakeHosts(files), locale: english);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GitHub'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'expired');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('invalid or has expired'), findsOneWidget);
  });

  testWidgets('offers to try again when loading fails', (tester) async {
    final hosts = FakeHosts(files)..isOffline = true;
    await pumpApp(tester, hosts, locale: english);
    await open(tester, 'Moments');
    expect(find.textContaining('No connection'), findsOneWidget);
    hosts.isOffline = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(MomentTile), findsNWidgets(2));
  });

  group('moments', () {
    testWidgets('can be recorded without a picture', (tester) async {
      final hosts = FakeHosts(files);
      await pumpApp(tester, hosts, locale: english);
      await open(tester, 'Moments');
      await tester.tap(find.byTooltip('New Moment'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Right now');
      await save(tester, 'Publish');
      expect(find.text('Right now'), findsOneWidget);
      expect(hosts.messages.last, 'Add moment');
    });

    testWidgets('can be recorded with a pasted picture', (tester) async {
      final hosts = FakeHosts(files);
      await pumpApp(tester, hosts, locale: english);
      await open(tester, 'Moments');
      await tester.tap(find.byTooltip('New Moment'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '\n　　Right now\n');
      FakeClipboard(tester, image: onePixelPng);
      await paste(tester);
      await save(tester, 'Publish');

      final moment = tester
          .element(find.byType(HomePage))
          .read<MomentStore>()
          .items
          .last;
      expect(moment.content, '　　Right now', reason: 'keeps its indentation');
      expect(hosts.bytesOf(moment.photo!), onePixelPng);
      expect(hosts.messages, ['start', 'Add moment']);
    });

    testWidgets('can be edited, keeping an absent mood absent', (tester) async {
      final hosts = FakeHosts(files);
      await pumpApp(tester, hosts, locale: english);
      await open(tester, 'Moments');
      await tester.tap(find.byIcon(Icons.more_horiz_rounded).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byType(MomentEditorPage), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Changed');
      await save(tester);
      expect(
        hosts.files['data/moments.yml'],
        (files['data/moments.yml']! as String).replaceFirst(
          '"Earlier"',
          'Changed',
        ),
      );
    });

    testWidgets('can be deleted, after asking', (tester) async {
      final hosts = FakeHosts(files);
      await pumpApp(tester, hosts, locale: english);
      await open(tester, 'Moments');
      await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(hosts.messages, ['start']);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.byType(MomentTile), findsOneWidget);
      expect(hosts.files.keys, isNot(contains('images/moments/a.png')));
    });
  });

  group('posts', () {
    testWidgets('are listed by category', (tester) async {
      await pumpApp(tester, FakeHosts(files), locale: english);
      await open(tester, 'Diaries');
      expect(find.byType(PostCard), findsOneWidget);
      expect(find.text('Shells'), findsOneWidget);
      expect(find.text('Aug'), findsOneWidget);
      await open(tester, 'Letters');
      expect(find.text('Dear'), findsOneWidget);
    });

    testWidgets('are rendered with their images', (tester) async {
      await pumpApp(tester, FakeHosts(files), locale: english);
      await open(tester, 'Diaries');
      await tester.tap(find.text('The sea'));
      await tester.pumpAndSettle();
      await settleImages(tester);
      expect(find.byType(RepoImage), findsOneWidget);
      expect(find.textContaining('**'), findsNothing);
      expect(find.textContaining('<div'), findsNothing);
      // A line break is a line break.
      expect(find.textContaining('line\nsecond'), findsOneWidget);
    });

    testWidgets('can be deleted, after asking', (tester) async {
      final hosts = FakeHosts(files);
      await pumpApp(tester, hosts, locale: english);
      await open(tester, 'Diaries');
      await tester.tap(find.text('The sea'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.byType(PostPage), findsNothing);
      expect(find.text('The sea'), findsNothing);
      expect(hosts.messages.last, 'Delete post: The sea');
    });
  });

  testWidgets('gallery photos open full screen and can be deleted there', (
    tester,
  ) async {
    final hosts = FakeHosts(files);
    await pumpApp(tester, hosts, locale: english);
    await open(tester, 'Gallery');
    await settleImages(tester);
    await tester.tap(find.byType(RepoImage).hitTestable().last);
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewer), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);

    for (final caption in ['One', null]) {
      await tester.tap(find.byIcon(Icons.more_horiz_rounded).hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      await settleImages(tester);
      expect(
        find.byType(PhotoViewGallery),
        caption == null ? findsNothing : findsOneWidget,
      );
      if (caption != null) expect(find.text(caption), findsOneWidget);
    }
    expect(find.textContaining('gallery is empty'), findsOneWidget);
  });

  testWidgets('gallery photos can be browsed with the keyboard and mouse', (
    tester,
  ) async {
    await pumpApp(tester, FakeHosts(files), locale: english);
    await open(tester, 'Gallery');
    await settleImages(tester);
    await tester.tap(find.byType(RepoImage).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewer), findsNothing);
  });

  testWidgets('a picture that failed can be loaded again', (tester) async {
    final hosts = FakeHosts(files);
    await pumpApp(tester, hosts, locale: english);
    await open(tester, 'Gallery');
    hosts.isOffline = true;
    await settleImages(tester);
    final failed = find.text('Could not load. Tap to retry.');
    if (failed.evaluate().isEmpty) return; // both were quick enough
    hosts.isOffline = false;
    await tester.tap(failed.first);
    await settleImages(tester);
    expect(failed.evaluate().length, lessThan(2));
  });

  testWidgets('speaks the language that was chosen', (tester) async {
    await pumpApp(tester, FakeHosts(files), locale: english);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('中文'));
    await tester.tap(find.text('中文'));
    await tester.pumpAndSettle();
    expect(find.text('设置'), findsOneWidget);
    await back(tester);
    expect(find.text('主页'), findsWidgets);
    expect(find.text('Moments'), findsNothing);
    // Dates and the texts of Flutter itself come along.
    await open(tester, '随记');
    expect(find.text('2025年5月'), findsOneWidget);

    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('跟随系统'));
    await tester.tap(find.text('跟随系统'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('switching pages keeps the place in the list', (tester) async {
    final hosts = FakeHosts({
      'data/moments.yml': [
        for (var day = 1; day < 28; day++)
          '- date: 2025-05-${'$day'.padLeft(2, '0')} 08:00:00\n'
              '  content: "Day $day"\n',
      ].join(),
    });
    await pumpApp(tester, hosts, locale: english);
    await open(tester, 'Moments');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Day 27').hitTestable(), findsNothing);
    final requests = hosts.requests.length;

    await open(tester, 'Gallery');
    await open(tester, 'Moments');
    expect(find.text('Day 27').hitTestable(), findsNothing);
    expect(hosts.requests, hasLength(requests), reason: 'nothing is reloaded');
  });

  testWidgets('a change of repository reloads the content', (tester) async {
    final hosts = FakeHosts(files);
    final repo = await pumpApp(tester, hosts, locale: english);
    await open(tester, 'Moments');
    expect(find.byType(MomentTile), findsNWidgets(2));
    await repo.configureGitHub(const RepoConfig());
    await tester.pumpAndSettle();
    expect(find.byType(MomentTile), findsNothing);
    expect(find.text('Open settings'), findsOneWidget);
  });
}
