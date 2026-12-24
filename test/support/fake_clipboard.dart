import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'temporary_directory.dart';

/// A clipboard for one test, holding text, a picture, or both.
class FakeClipboard {
  FakeClipboard(WidgetTester tester, {this.text, this.image}) {
    final messenger = tester.binding.defaultBinaryMessenger;
    const pasteboard = MethodChannel('pasteboard');
    messenger
      ..setMockMethodCallHandler(SystemChannels.platform, _answer)
      ..setMockMethodCallHandler(pasteboard, _answerPasteboard);
    addTearDown(
      () => messenger
        ..setMockMethodCallHandler(SystemChannels.platform, null)
        ..setMockMethodCallHandler(pasteboard, null),
    );
  }

  String? text;
  Uint8List? image;

  /// Holds back the picture until it completes, as if it were a large one.
  Completer<void>? delay;

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      case 'Clipboard.hasStrings':
        return {'value': text?.isNotEmpty ?? false};
      case 'Clipboard.getData':
        return text == null ? null : {'text': text};
      case 'Clipboard.setData':
        text = (call.arguments as Map)['text'] as String?;
    }
    return null;
  }

  Future<Object?> _answerPasteboard(MethodCall call) async {
    final image = this.image;
    if (call.method != 'image' || image == null) return null;
    await delay?.future;
    if (!Platform.isWindows) return image;
    // On Windows the plugin hands over a file.
    final file = temporaryDirectory().childFile('clip');
    return (file..writeAsBytesSync(image)).path;
  }
}
