import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qing_space/core/widgets/repo_image.dart';
import 'package:qing_space/features/posts/editor/markdown_controller.dart';
import 'package:qing_space/features/posts/editor/markdown_field.dart';
import 'package:qing_space/features/posts/post_page.dart';

import '../support/fake_clipboard.dart';
import '../support/fake_hosts.dart';
import '../support/harness.dart';
import '../support/temporary_directory.dart';

const path = 'data/posts/The sea.md';
const source =
    '---\ntitle: The sea\nid: 4\ndate: 2025-08-02 21:30:00\n'
    'category: Diaries\n---\n\n'
    'We **finally** went.\n\n![pier](/images/posts/1.png)\n\n## Later\n';

final body = find.descendant(
  of: find.byType(MarkdownField),
  matching: find.byType(TextField),
);
final pictures = find.descendant(
  of: find.byType(MarkdownField),
  matching: find.byType(Image),
);

MarkdownController controllerOf(WidgetTester tester) =>
    tester.widget<TextField>(body).controller! as MarkdownController;

/// Opens the existing post in the editor.
Future<FakeHosts> openPost(WidgetTester tester) async {
  final hosts = FakeHosts({path: source, 'images/posts/1.png': onePixelPng});
  await pumpApp(tester, hosts, locale: const Locale('en'));
  await tester.tap(find.text('Diaries').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('The sea'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Edit'));
  await settleImages(tester);
  return hosts;
}

/// Starts a new post from the list of diaries.
Future<FakeHosts> startPost(WidgetTester tester) async {
  final hosts = FakeHosts({path: source});
  await pumpApp(tester, hosts, locale: const Locale('en'));
  await tester.tap(find.text('Diaries').last);
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('New Post'));
  await tester.pumpAndSettle();
  return hosts;
}

/// Drops files with the given contents onto the page.
Future<void> drop(WidgetTester tester, List<List<int>> files) async {
  final directory = temporaryDirectory();
  final target = tester.widget<DropTarget>(find.byType(DropTarget));
  await tester.runAsync(() async {
    target.onDragDone!(
      DropDoneDetails(
        files: [
          for (final (index, bytes) in files.indexed)
            DropItemFile(
              (directory.childFile('$index')..writeAsBytesSync(bytes)).path,
            ),
        ],
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
  });
  await settleImages(tester);
}

Future<void> goBack(WidgetTester tester) async {
  await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows pictures as pictures, not as paths', (tester) async {
    await openPost(tester);
    expect(
      find.descendant(of: body, matching: find.byType(RepoImage)),
      findsOneWidget,
    );
    expect(find.text('pier'), findsOneWidget);
    expect(controllerOf(tester).text, isNot(contains('images/posts')));
    expect(find.textContaining('images/posts'), findsNothing);
  });

  testWidgets('keeps the empty line below a picture', (tester) async {
    // A picture as wide as the line used to swallow the break after it.
    await openPost(tester);
    final controller = controllerOf(tester);
    final field = tester
        .state<EditableTextState>(
          find.descendant(of: body, matching: find.byType(EditableText)),
        )
        .renderEditable;
    double top(int offset) =>
        field.getLocalRectForCaret(TextPosition(offset: offset)).top;
    final below = controller.text.indexOf('## Later');
    expect(top(below - 1), greaterThan(top(below - 2)));
    expect(top(below), greaterThan(top(below - 1)));
  });

  testWidgets('selects a picture with a tap and removes it', (tester) async {
    final hosts = await openPost(tester);
    await tester.tap(pictures);
    await tester.pump(const Duration(milliseconds: 400));
    final selection = controllerOf(tester).selection;
    expect(selection.end - selection.start, 1);

    await press(tester, LogicalKeyboardKey.backspace);
    expect(pictures, findsNothing);

    await save(tester);
    expect(find.byType(PostPage), findsOneWidget);
    expect(hosts.files.keys, [path]);
    expect(hosts.files[path], isNot(contains('images/posts')));
    expect(hosts.messages, ['start', 'Update post: The sea']);
  });

  testWidgets('captions a picture', (tester) async {
    final hosts = await openPost(tester);
    await tester.tap(pictures);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Caption'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'The [old] pier');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('The  old  pier'), findsOneWidget);

    await save(tester);
    expect(
      hosts.files[path],
      source.replaceFirst('![pier]', '![The  old  pier]'),
    );
  });

  testWidgets('saves a new post with a pasted picture', (tester) async {
    final hosts = await startPost(tester);
    await tester.enterText(find.byType(TextField).first, 'A day: out');
    await tester.enterText(body, 'Look:');
    FakeClipboard(tester, image: onePixelPng);
    await paste(tester);
    expect(pictures, findsOneWidget);
    expect(hosts.messages, ['start'], reason: 'nothing is uploaded yet');

    await save(tester, 'Publish');
    expect(hosts.messages, ['start', 'Add post: A day: out']);
    final image = hosts.files.keys.singleWhere(
      (path) => path.startsWith('images/'),
    );
    expect(hosts.bytesOf(image), onePixelPng);
    final post = hosts.files['data/posts/A day out.md']!;
    expect(post, startsWith('---\ntitle: "A day: out"\nid: 5\ndate: '));
    expect(post, contains('category: Diaries\n'));
    expect(post, endsWith('---\n\nLook:\n\n![](/$image)\n'));

    // Back on the list, which shows it without having to be refreshed.
    expect(find.text('A day: out'), findsOneWidget);
  });

  testWidgets('pastes text as text', (tester) async {
    await startPost(tester);
    await tester.enterText(body, '');
    FakeClipboard(tester, text: 'just text', image: onePixelPng);
    await paste(tester);
    expect(controllerOf(tester).text, 'just text');
  });

  testWidgets('takes dropped pictures, and says so if some are not', (
    tester,
  ) async {
    await startPost(tester);
    await drop(tester, [
      onePixelPng,
      [1, 2, 3],
    ]);
    expect(controllerOf(tester).pickedImages, hasLength(1));
    expect(find.textContaining('not pictures'), findsOneWidget);
  });

  testWidgets('adds a picture next to the one that is selected', (
    tester,
  ) async {
    final hosts = await openPost(tester);
    await tester.tap(pictures);
    await tester.pump(const Duration(milliseconds: 400));
    await drop(tester, [onePixelPng]);
    expect(pictures, findsNWidgets(2));
    await save(tester);
    expect(hosts.files.keys, contains('images/posts/1.png'));
  });

  testWidgets('waits for a picture that is still being pasted', (tester) async {
    final hosts = await openPost(tester);
    final clipboard = FakeClipboard(
      tester,
      image: Uint8List.fromList([...onePixelPng, 0]),
    )..delay = Completer();
    await tester.enterText(body, 'text');
    await tester.runAsync(() async {
      await press(tester, LogicalKeyboardKey.keyV, control: true);
      await press(tester, LogicalKeyboardKey.keyS, control: true);
      await tester.pump();
      clipboard.delay!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await settleImages(tester);
    expect(find.byType(PostPage), findsOneWidget);
    expect(
      hosts.files[path],
      matches(RegExp(r'text\n\n!\[\]\(/images/posts/\S+\.png\)\n$')),
    );
  });

  testWidgets('does not accept pictures any more while saving', (tester) async {
    final hosts = await openPost(tester);
    await tester.enterText(body, 'text');
    final answer = Completer<void>();
    hosts.intercept = (request) async {
      if (request.method == 'PATCH') await answer.future;
      return null;
    };
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.widget<DropTarget>(find.byType(DropTarget)).enable, isFalse);
    answer.complete();
    await tester.pumpAndSettle();
    expect(hosts.files[path], endsWith('text\n'));
  });

  testWidgets('moves a picture from one post to another', (tester) async {
    const other = 'data/posts/Other.md';
    final hosts = FakeHosts({
      path: source,
      other: source.replaceAll('The sea', 'Other').replaceAll('1.png', '2.png'),
      'images/posts/1.png': onePixelPng,
      'images/posts/2.png': [...onePixelPng, 0],
    });
    await pumpApp(tester, hosts, locale: const Locale('en'));
    final clipboard = FakeClipboard(tester);
    await tester.tap(find.text('Diaries').last);
    await tester.pumpAndSettle();

    Future<void> edit(String title) async {
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit'));
      await settleImages(tester);
    }

    await edit('The sea');
    await tester.tap(pictures);
    await tester.pump(const Duration(milliseconds: 400));
    await press(tester, LogicalKeyboardKey.keyX, control: true);
    expect(clipboard.text, '![pier](/images/posts/1.png)');
    await save(tester);
    expect(hosts.files.keys, isNot(contains('images/posts/1.png')));
    await goBack(tester);

    await edit('Other');
    await tester.showKeyboard(body);
    final controller = controllerOf(tester);
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
    await tester.pump();
    await paste(tester);
    expect(pictures, findsNWidgets(2));
    await save(tester);
    expect(hosts.files[other], contains('![pier](/images/posts/1.png)'));
    expect(
      hosts.bytesOf('images/posts/1.png'),
      onePixelPng,
      reason: 'the file went with the first post, and has to come back',
    );
  });

  testWidgets('continues lists, and ends them on an empty item', (
    tester,
  ) async {
    await startPost(tester);
    Future<void> type(String text) async {
      final controller = controllerOf(tester);
      for (final character in text.split('')) {
        final caret = controller.selection.baseOffset;
        tester.testTextInput.updateEditingValue(
          controller.value.replaced(TextRange.collapsed(caret), character),
        );
        await tester.pump();
      }
    }

    await tester.showKeyboard(body);
    controllerOf(tester).selection = const TextSelection.collapsed(offset: 0);
    await tester.pump();
    await type('- one\ntwo\n\nend');
    expect(controllerOf(tester).text, '- one\n- two\nend');
    await type('\n9. a\nb');
    expect(controllerOf(tester).text, '- one\n- two\nend\n9. a\n10. b');
  });

  testWidgets('formats with shortcuts', (tester) async {
    await startPost(tester);
    await tester.enterText(body, 'bold');
    final controller = controllerOf(tester)
      ..selection = const TextSelection(baseOffset: 0, extentOffset: 4);
    await tester.pump();
    await press(tester, LogicalKeyboardKey.keyB, control: true);
    expect(controller.text, '**bold**');
  });

  testWidgets('asks before throwing work away', (tester) async {
    await startPost(tester);
    final back = tester.state<NavigatorState>(find.byType(Navigator));

    await tester.enterText(body, 'precious');
    await tester.pump();
    await back.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(controllerOf(tester).text, 'precious');

    await back.maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(body, findsNothing);
  });

  testWidgets('going back closes the details first', (tester) async {
    await startPost(tester);
    await tester.enterText(body, 'precious');
    await tester.pump();
    await tester.tap(find.byTooltip('Post Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Custom Properties'), findsOneWidget);
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Custom Properties'), findsNothing);
    expect(find.text('Discard changes?'), findsNothing);
    expect(controllerOf(tester).text, 'precious');
  });

  testWidgets('saves with the details open', (tester) async {
    final hosts = await startPost(tester);
    await tester.enterText(find.byType(TextField).first, 'Fresh');
    await tester.tap(find.byTooltip('Post Settings'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Add Tag'), 'sea');
    await press(tester, LogicalKeyboardKey.keyS, control: true);
    await tester.pumpAndSettle();
    expect(body, findsNothing, reason: 'the page is closed, not the panel');
    expect(find.text('Fresh'), findsOneWidget);
    expect(hosts.messages, ['start', 'Add post: Fresh']);
    expect(
      hosts.files['data/posts/Fresh.md'],
      contains('tags: [sea]'),
      reason: 'typed, if not confirmed',
    );
  });

  testWidgets('keeps a tag that was being typed when the panel closed', (
    tester,
  ) async {
    final hosts = await openPost(tester);
    await tester.tap(find.byTooltip('Post Settings'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Add Tag'), 'sea');
    await goBack(tester);
    await save(tester);
    expect(hosts.files[path], contains('tags: [sea]'));
  });

  testWidgets('does not let custom fields get in the way of others', (
    tester,
  ) async {
    final hosts = FakeHosts({
      path: source.replaceFirst(
        'id: 4\n',
        'id: 4\nstops: [a, "b, c"]\nnote: |\n  one\n  two\n',
      ),
    });
    await pumpApp(tester, hosts, locale: const Locale('en'));
    await tester.tap(find.text('Diaries').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('The sea'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Post Settings'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();

    TextField field(String name) =>
        tester.widget(find.widgetWithText(TextField, name));
    expect(field('stops').readOnly, isTrue);
    expect(field('note').controller!.text, 'one\ntwo');
    await tester.enterText(find.widgetWithText(TextField, 'note'), 'one\n2');

    await tester.tap(find.text('Add Field'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'tags');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.textContaining('This name already'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '@home: 1');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '@home: 1'), 'yes');
    await goBack(tester);
    await save(tester);
    expect(hosts.files[path], contains('stops: [a, "b, c"]\n'));
    expect(hosts.files[path], contains(r'note: "one\n2"'));
    expect(hosts.files[path], contains('"@home: 1": yes\n'));
  });

  testWidgets('edits the details', (tester) async {
    final hosts = await openPost(tester);
    await tester.tap(find.byTooltip('Post Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ada'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Add Tag'),
      'sea，summer',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Field'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'weather');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'weather'), '晴');
    await tester.pump();
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Letters').last);
    await tester.pump();
    await save(tester);
    expect(
      hosts.files[path],
      source.replaceFirst(
        'category: Diaries\n',
        'category: Letters\nauthor: [Ada]\ntags: [sea, summer]\nweather: 晴\n',
      ),
    );
  });

  testWidgets('leaves without a word when nothing changed', (tester) async {
    await openPost(tester);
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(PostPage), findsOneWidget);
    expect(body, findsNothing);
  });

  testWidgets('asks before overwriting changes made elsewhere', (tester) async {
    final hosts = await openPost(tester);
    hosts.push({path: source.replaceFirst('went', 'left')});
    await tester.enterText(body, 'Mine');
    await tester.tap(find.text('Save'));
    // Saving is still in progress behind the question, so nothing settles.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Changed elsewhere'), findsOneWidget);
    expect(hosts.files[path], contains('left'));

    await tester.tap(find.text('Save anyway'));
    await tester.pumpAndSettle();
    expect(hosts.files[path], endsWith('Mine\n'));
  });

  testWidgets('asks again when it is edited twice in a row', (tester) async {
    final hosts = await openPost(tester);
    await tester.enterText(body, 'First');
    await save(tester);
    hosts.push({path: '${hosts.files[path]}\nPartner’s addition\n'});

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(body, 'Second');
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Changed elsewhere'), findsOneWidget);
    expect(hosts.files[path], contains('Partner’s addition'));
  });

  testWidgets('keeps the text when saving fails', (tester) async {
    final hosts = await openPost(tester);
    await tester.enterText(body, 'Mine');
    hosts.isOffline = true;
    await save(tester);
    expect(find.textContaining('No connection'), findsOneWidget);
    expect(controllerOf(tester).text, 'Mine');
  });

  testWidgets('can be used with a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await openPost(tester);
    expect(find.byTooltip('Bold'), findsOneWidget);
    semantics.dispose();
  });
}
