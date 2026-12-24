import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import 'release.dart';
import 'update_service.dart';

/// Looks for a new release and offers it, if it is time to and there is one.
Future<void> offerUpdate(BuildContext context) async {
  final release = await context.read<UpdateService>().checkInBackground();
  if (release != null && context.mounted) {
    await showUpdateDialog(context, release, canSkip: true);
  }
}

/// Presents [release], and downloads and installs it if the user agrees.
Future<void> showUpdateDialog(
  BuildContext context,
  Release release, {
  bool canSkip = false,
}) => showDialog(
  context: context,
  barrierDismissible: false,
  builder: (_) => _UpdateDialog(release, canSkip: canSkip),
);

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog(this.release, {required this.canSkip});

  final Release release;
  final bool canSkip;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  late final _service = context.read<UpdateService>();

  StreamSubscription<double?>? _download;
  double? _progress;
  Object? _error;

  @override
  void dispose() {
    _download?.cancel();
    super.dispose();
  }

  void _install(ReleaseAsset apk) => setState(() {
    _error = null;
    _progress = null;
    _download = _service
        .install(apk)
        .listen(
          (progress) => setState(() => _progress = progress),
          onError: (Object error) => setState(() {
            _download = null;
            _error = error;
          }),
          onDone: () {
            if (_error == null && mounted) Navigator.pop(context);
          },
          cancelOnError: true,
        );
  });

  void _openPage() {
    launchUrl(
      Uri.parse(widget.release.pageUrl),
      mode: LaunchMode.externalApplication,
    );
    Navigator.pop(context);
  }

  void _skip() {
    _service.skip(widget.release);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Release(:version, :notes, :installable) = widget.release;
    final isDownloading = _download != null;
    return AlertDialog(
      icon: Icon(Icons.system_update_rounded, color: context.colors.primary),
      title: Text(l10n.updateAvailable('$version')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 420),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 16,
          children: [
            Text(
              l10n.currentVersion(AppInfo.version),
              textAlign: .center,
              style: context.texts.bodySmall,
            ),
            if (notes.isNotEmpty)
              Flexible(
                child: SingleChildScrollView(child: MarkdownBody(data: notes)),
              ),
            if (isDownloading) LinearProgressIndicator(value: _progress),
            if (_error case final error?)
              Text(
                error is InstallerUnavailable
                    ? l10n.installerUnavailable
                    : l10n.describe(error),
                style: TextStyle(color: context.colors.error),
              ),
          ],
        ),
      ),
      actions: [
        if (widget.canSkip && !isDownloading)
          TextButton(onPressed: _skip, child: Text(l10n.skipVersion)),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isDownloading ? l10n.cancel : l10n.later),
        ),
        if (!isDownloading)
          installable != null
              ? FilledButton(
                  onPressed: () => _install(installable),
                  child: Text(l10n.installNow),
                )
              : FilledButton(
                  onPressed: _openPage,
                  child: Text(l10n.goToDownload),
                ),
      ],
    );
  }
}
