import 'package:flutter/foundation.dart';

/// Notes that [what] failed, for whoever reads the console.
///
/// Errors quote the address they are about, and Gitee takes its access token
/// as part of that. It has no business in a log.
void logFailure(String what, Object error, [StackTrace? stack]) => debugPrint(
  [
    '$what: ${'$error'.replaceAll(_token, 'access_token=…')}',
    ?stack,
  ].join('\n'),
);

final _token = RegExp(r'access_token=[^&\s]*');
