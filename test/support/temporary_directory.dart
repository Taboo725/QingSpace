import 'package:file/file.dart';
import 'package:file/local.dart';
import 'package:flutter_test/flutter_test.dart';

/// A directory for the current test, which is gone again after it.
Directory temporaryDirectory() {
  final directory = const LocalFileSystem().systemTempDirectory.createTempSync(
    'qing_space_test_',
  );
  addTearDown(() {
    try {
      directory.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows refuses while a picture in there is still being read.
    }
  });
  return directory;
}
