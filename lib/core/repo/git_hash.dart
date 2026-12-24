import 'dart:convert';

import 'package:crypto/crypto.dart';

/// The hash git knows [bytes] by.
///
/// Two files with the same hash have the same contents, whichever host they
/// are on, so this tells whether a file is still the one that was read.
String gitHash(List<int> bytes) =>
    '${sha1.convert([...utf8.encode('blob ${bytes.length}\x00'), ...bytes])}';
