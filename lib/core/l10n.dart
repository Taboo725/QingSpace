import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import 'repo/content_repository.dart';
import 'repo/repo_host.dart';

export '../l10n/app_localizations.dart';

extension LocalisedContext on BuildContext {
  /// The app's texts in the user's language; see `lib/l10n/`.
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Dates and errors, worded for the user.
extension Wording on AppLocalizations {
  /// `2025年4月29日` / `Apr 29, 2025`
  String date(DateTime date) => DateFormat.yMMMd(localeName).format(date);

  /// `2025年4月` / `April 2025`
  String month(DateTime date) => DateFormat.yMMMM(localeName).format(date);

  /// `4月` / `Apr`
  String shortMonth(DateTime date) => DateFormat.MMM(localeName).format(date);

  /// `周二` / `Tue`
  String weekday(DateTime date) => DateFormat.E(localeName).format(date);

  /// What went wrong, in terms of what the user can do about it.
  String describe(Object error) => switch (error) {
    RepoNotConfigured() => errorNotConfigured,
    StaleContent() => errorStale,
    RepoException(isUnauthorized: true) => errorUnauthorized,
    RepoException(isForbidden: true) => errorForbidden,
    RepoException(isNotFound: true) => errorNotFound,
    RepoException(isConflict: true) => errorStale,
    RepoException(:final statusCode) => errorServer(statusCode),
    FormatException(:final message) => errorMalformed(message),
    TimeoutException() ||
    SocketException() ||
    HttpException() ||
    http.ClientException() => errorNetwork,
    _ => errorUnknown,
  };
}
