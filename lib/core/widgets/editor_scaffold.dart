import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../theme/app_theme.dart';
import 'feedback.dart';
import 'image_inbox.dart';

/// The platform's shortcut on [key]: ⌘ on Apple devices, Ctrl elsewhere.
SingleActivator shortcut(LogicalKeyboardKey key) {
  final isApple =
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;
  return SingleActivator(key, meta: isApple, control: !isApple);
}

/// The page around a form that creates or edits something.
///
/// Saves at the press of a button or Ctrl+S, holds still while it does, and
/// asks before throwing changes away.
class EditorScaffold<T extends Object> extends StatefulWidget {
  const EditorScaffold({
    super.key,
    required this.title,
    required this.saveLabel,
    this.changes,
    required this.hasChanges,
    required this.onSave,
    this.status,
    this.intake,
    this.shortcuts = const {},
    this.toolbar,
    this.endDrawer,
    required this.child,
  });

  final String title;
  final String saveLabel;

  /// Notifies when the answer of [hasChanges] may be a different one, if that
  /// can happen without this widget being rebuilt.
  final Listenable? changes;
  final ValueGetter<bool> hasChanges;

  /// Saves, and returns what to close the page with — or null to stay on it.
  final Future<T?> Function() onSave;

  /// What exactly is going on while saving, if there is something to tell.
  final ValueListenable<String?>? status;

  /// Takes pictures that are dropped anywhere on the page, or pasted.
  final ImageIntake? intake;

  final Map<ShortcutActivator, VoidCallback> shortcuts;

  /// Goes below the form. Makes way for a progress bar while saving.
  final Widget? toolbar;
  final Widget? endDrawer;
  final Widget child;

  @override
  State<EditorScaffold<T>> createState() => _EditorScaffoldState<T>();
}

class _EditorScaffoldState<T extends Object> extends State<EditorScaffold<T>> {
  final _scaffold = GlobalKey<ScaffoldState>();
  bool _isSaving = false;

  Future<void> _save() async {
    if (_isSaving) return;
    // Whatever was typed from here on would be lost. Fields that hand over
    // their contents when they are left get to do so first.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    await WidgetsBinding.instance.endOfFrame;
    await widget.intake?.settled;
    if (!mounted) return;
    T? result;
    await context.attempt(() async => result = await widget.onSave());
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (result == null) return;
    // An open drawer counts as a step of its own on the way back.
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    while (route.willHandlePopInternally) {
      navigator.pop();
    }
    navigator.pop(result);
  }

  /// Handles an attempt to leave that would lose something.
  Future<void> _onBack() async {
    if (_isSaving) return;
    if (_scaffold.currentState!.isEndDrawerOpen) {
      return _scaffold.currentState!.closeEndDrawer();
    }
    final l10n = context.l10n;
    final confirmed = await context.confirm(
      title: l10n.discardTitle,
      message: l10n.discardMessage,
      action: l10n.discard,
    );
    if (confirmed && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.changes ?? const AlwaysStoppedAnimation(null),
    builder: (context, child) => PopScope(
      canPop: !_isSaving && !widget.hasChanges(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: child!,
    ),
    child: CallbackShortcuts(
      bindings: {shortcut(LogicalKeyboardKey.keyS): _save, ...widget.shortcuts},
      child: Scaffold(
        key: _scaffold,
        backgroundColor: context.colors.surface,
        endDrawer: widget.endDrawer,
        appBar: AppBar(
          backgroundColor: context.colors.surface,
          title: Text(widget.title),
          actions: [
            FilledButton(
              onPressed: _isSaving ? null : _save,
              child: Text(widget.saveLabel),
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: AbsorbPointer(
          absorbing: _isSaving,
          // Everything here belongs to the text being edited, which would lose
          // focus if a tap on it counted as "outside".
          child: TextFieldTapRegion(
            child: Column(
              children: [
                Expanded(
                  child: switch (widget.intake) {
                    final intake? => ImageInbox(
                      intake: intake,
                      isOpen: !_isSaving,
                      child: widget.child,
                    ),
                    null => widget.child,
                  },
                ),
                if (_isSaving) _SavingBar(widget.status) else ?widget.toolbar,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _SavingBar extends StatelessWidget {
  const _SavingBar(this.status);

  final ValueListenable<String?>? status;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Column(
      children: [
        const LinearProgressIndicator(minHeight: 2),
        SizedBox(
          height: 48,
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: status ?? const AlwaysStoppedAnimation(null),
              builder: (context, message, _) => Text(
                message ?? context.l10n.saving,
                style: context.texts.bodySmall,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
