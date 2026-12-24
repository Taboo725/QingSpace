import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qing_space/core/repo/local_image.dart';

import '../support/fake_hosts.dart';
import '../support/temporary_directory.dart';

/// An uncompressed 2×1 picture, as Windows puts screenshots on the clipboard.
final Uint8List bitmap = () {
  final data = ByteData(62)
    ..setUint16(0, 0x424D) // "BM"
    ..setUint32(2, 62, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, 2, Endian.little)
    ..setInt32(22, 1, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little)
    ..setUint32(34, 8, Endian.little)
    ..setUint32(54, 0xFF0000FF);
  return data.buffer.asUint8List();
}();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('formats are told by content, not by name', () async {
    for (final (extension, signature) in [
      ('jpg', [0xFF, 0xD8, 0xFF, 0xE0]),
      ('gif', 'GIF89a'.codeUnits),
      ('webp', 'RIFF....WEBPVP8 '.codeUnits),
      ('heic', '....ftypheic'.codeUnits),
      ('png', onePixelPng),
    ]) {
      final image = await LocalImage.fromBytes(Uint8List.fromList(signature));
      expect(image!.extension, extension);
    }
    for (final other in [
      '%PDF-1.7',
      '',
      'BMX',
      '....ftypmp42',
      '....ftypisom',
    ]) {
      final image = await LocalImage.fromBytes(
        Uint8List.fromList(other.codeUnits),
      );
      expect(image, isNull, reason: other);
    }
  });

  test('bitmaps are compressed', () async {
    final image = (await LocalImage.fromBytes(bitmap))!;
    expect(image.extension, 'png');
    final codec = await ui.instantiateImageCodec(image.bytes);
    final frame = (await codec.getNextFrame()).image;
    expect((frame.width, frame.height), (2, 1));
  });

  test('files that are not pictures are left out', () async {
    final directory = temporaryDirectory();
    XFile file(String name, List<int> bytes) =>
        XFile((directory.childFile(name)..writeAsBytesSync(bytes)).path);
    final images = await LocalImage.fromFiles([
      file('really-a-png.txt', onePixelPng),
      file('not-a-picture.png', 'hello'.codeUnits),
      file('empty.jpg', const []),
    ]);
    expect(images.single.extension, 'png');
    expect(images.single.bytes, onePixelPng);
  });
}
