import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../theme/app_theme.dart';
import '../utils/log.dart';
import 'layout.dart';

/// Talking to the user outside the flow of the page.
extension UserFeedback on BuildContext {
  /// Shows [message] at the bottom of the window for a moment.
  void notify(String message) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), width: isCompact ? null : 420),
      );
  }

  /// Asks before something is lost. True only if the user explicitly agrees.
  Future<bool> confirm({
    required String title,
    required String message,
    required String action,
  }) async {
    final agreed = await showDialog<bool>(
      context: this,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.colors.error,
              foregroundColor: context.colors.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return agreed ?? false;
  }

  /// Runs [action] and tells the user if it fails. Returns whether it worked.
  ///
  /// With [isBlocking], the page cannot be used until it is done.
  Future<bool> attempt(
    Future<void> Function() action, {
    bool isBlocking = false,
  }) async {
    final navigator = Navigator.of(this);
    final barrier = isBlocking ? _BusyRoute() : null;
    if (barrier != null) unawaited(navigator.push(barrier));
    try {
      await action();
      return true;
    } catch (error, stack) {
      logFailure('Action failed', error, stack);
      if (mounted) notify(l10n.describe(error));
      return false;
    } finally {
      if (barrier != null) navigator.removeRoute(barrier);
    }
  }
}

/// Covers the page with a spinner that cannot be dismissed.
class _BusyRoute extends RawDialogRoute<void> {
  _BusyRoute()
    : super(
        barrierDismissible: false,
        barrierColor: Colors.black12,
        pageBuilder: (_, _, _) => const PopScope(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
}
