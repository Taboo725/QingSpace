import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pasteboard/pasteboard.dart';

import '../utils/log.dart';

/// A picture chosen on this device that is not in the repository yet.
class LocalImage {
  LocalImage(this.bytes, this.extension);

  final Uint8List bytes;

  /// File extension matching the actual format, without the dot.
  final String extension;

  /// Its git hash once uploaded, so a retried save does not send it again.
  String? sha;

  /// Asks the user for one picture. There is none if they back out.
  static Future<List<LocalImage>> pick() async =>
      fromFiles([?await ImagePicker().pickImage(source: ImageSource.gallery)]);

  /// Asks the user for any number of pictures.
  static Future<List<LocalImage>> pickMany() async =>
      fromFiles(await ImagePicker().pickMultiImage());

  /// The pictures among [files], leaving out anything else.
  static Future<List<LocalImage>> fromFiles(Iterable<XFile> files) async => [
    for (final file in files) ?await LocalImage.fromFile(file),
  ];

  static Future<LocalImage?> fromFile(XFile file) async {
    try {
      // Look before loading: it may be a two-hour video.
      final start = await file.openRead(0, 16).expand((part) => part).toList();
      if (imageFormat(start) == null) return null;
      return await fromBytes(await file.readAsBytes());
    } on Exception catch (e) {
      logFailure('Not a file that can be read', e); // a folder, for one
      return null;
    }
  }

  /// The pictures on the clipboard, copied as an image or as image files.
  static Future<List<LocalImage>> fromClipboard() async {
    try {
      if (await Pasteboard.image case final bytes?) {
        return [?await fromBytes(bytes)];
      }
      return await fromFiles((await Pasteboard.files()).map(XFile.new));
    } on Exception catch (e) {
      // Not every platform can tell what kind of thing it holds.
      logFailure('No pictures to be had from the clipboard', e);
      return const [];
    }
  }

  /// Wraps [bytes] if they are a picture.
  static Future<LocalImage?> fromBytes(Uint8List bytes) async {
    final format = imageFormat(bytes);
    if (format == null) return null;
    if (format != 'bmp') return LocalImage(bytes, format);
    // What Windows puts on the clipboard: megabytes for a single screenshot.
    final png = await _toPng(bytes);
    return png == null ? null : LocalImage(png, 'png');
  }

  static Future<Uint8List?> _toPng(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      codec.dispose();
      return png?.buffer.asUint8List();
    } on Exception catch (e) {
      logFailure('Not a picture after all', e);
      return null;
    }
  }
}

/// The usual file extension for the picture in [bytes], or null if they are not
/// one. The start of a file is enough to tell.
///
/// Goes by signature, because file names lie and clipboards have none.
String? imageFormat(List<int> bytes) => switch (bytes) {
  [0x89, 0x50, 0x4E, 0x47, ...] => 'png',
  [0xFF, 0xD8, 0xFF, ...] => 'jpg',
  [0x47, 0x49, 0x46, 0x38, ...] => 'gif',
  [0x42, 0x4D, ...] => 'bmp',
  [0x52, 0x49, 0x46, 0x46, _, _, _, _, 0x57, 0x45, 0x42, 0x50, ...] => 'webp',
  // A container that also holds videos; the brand after "ftyp" tells.
  [_, _, _, _, 0x66, 0x74, 0x79, 0x70, final a, final b, final c, _, ...]
      when const {
        'hei',
        'hev',
        'mif',
        'msf',
      }.contains(String.fromCharCodes([a, b, c])) =>
    'heic',
  _ => null,
};
