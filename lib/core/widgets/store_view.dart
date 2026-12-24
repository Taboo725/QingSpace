import 'package:flutter/material.dart';

import '../l10n.dart';
import '../repo/content_repository.dart';
import '../repo/content_store.dart';
import '../theme/app_theme.dart';
import 'feedback.dart';

/// Shows what a [ContentStore] holds — or that it is loading, empty or failed.
///
/// Every page that lists content goes through this, so they all load, refresh
/// and fail the same way.
class StoreView<T> extends StatefulWidget {
  const StoreView({
    super.key,
    required this.store,
    required this.emptyIcon,
    required this.emptyMessage,
    this.isEmpty,
    required this.builder,
  });

  final ContentStore<T> store;
  final IconData emptyIcon;
  final String emptyMessage;

  /// Whether there is nothing to show; by default, whether there are no items.
  final bool Function(List<T> items)? isEmpty;

  /// Builds the content. It must be scrollable for pull-to-refresh to work.
  final Widget Function(BuildContext context, List<T> items) builder;

  @override
  State<StoreView<T>> createState() => _StoreViewState<T>();
}

class _StoreViewState<T> extends State<StoreView<T>> {
  @override
  void initState() {
    super.initState();
    widget.store.load();
  }

  Future<void> _refresh() async {
    await widget.store.refresh();
    // With older content still on show, the failure would go unnoticed.
    final error = widget.store.error;
    if (error != null && widget.store.items.isNotEmpty && mounted) {
      context.notify(context.l10n.describe(error));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final ContentStore(:items, :error, :isPending) = widget.store;
      if (isPending) return const Center(child: CircularProgressIndicator());
      final isEmpty = widget.isEmpty?.call(items) ?? items.isEmpty;
      return RefreshIndicator(
        onRefresh: _refresh,
        child: switch (error) {
          final error? when items.isEmpty => _Status.error(
            context,
            error,
            onRetry: _refresh,
          ),
          _ when isEmpty => _Status(
            icon: widget.emptyIcon,
            message: widget.emptyMessage,
          ),
          _ => widget.builder(context, items),
        },
      );
    },
  );
}

/// An icon and a sentence in the middle of an otherwise empty page.
class _Status extends StatelessWidget {
  const _Status({required this.icon, required this.message, this.action});

  factory _Status.error(
    BuildContext context,
    Object error, {
    required VoidCallback onRetry,
  }) {
    final needsSetup = error is RepoNotConfigured;
    return _Status(
      icon: needsSetup ? Icons.cloud_queue_rounded : Icons.cloud_off_rounded,
      message: context.l10n.describe(error),
      action: OutlinedButton(
        onPressed: needsSetup
            ? () => Navigator.pushNamed(context, '/settings')
            : onRetry,
        child: Text(
          needsSetup ? context.l10n.openSettings : context.l10n.retry,
        ),
      ),
    );
  }

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // Scrollable even though it fits, so that it can be pulled to refresh.
    builder: (context, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Container(
        height: constraints.maxHeight,
        padding: const .all(32),
        alignment: .center,
        child: Column(
          mainAxisSize: .min,
          spacing: 16,
          children: [
            Icon(icon, size: 44, color: context.colors.outline),
            Text(message, textAlign: .center, style: context.texts.bodySmall),
            ?action,
          ],
        ),
      ),
    ),
  );
}
