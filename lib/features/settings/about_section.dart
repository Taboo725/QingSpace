import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../core/l10n.dart';
import '../update/update_dialog.dart';
import '../update/update_service.dart';
import 'settings_section.dart';

class AboutSection extends StatefulWidget {
  const AboutSection({super.key});

  @override
  State<AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends State<AboutSection> {
  late final _updates = context.read<UpdateService>();
  bool _isChecking = false;

  /// How the last check for updates went, if there was one.
  String? _outcome;

  Future<void> _checkForUpdate() async {
    final l10n = context.l10n;
    setState(() => _isChecking = true);
    try {
      final release = await _updates.check();
      _outcome = release == null
          ? l10n.upToDate
          : l10n.updateAvailable('${release.version}');
      if (release != null && mounted) {
        await showUpdateDialog(context, release);
      }
    } catch (error) {
      _outcome = l10n.describe(error);
    }
    if (mounted) setState(() => _isChecking = false);
  }

  Future<void> _showChangelog() async {
    final changelog = await rootBundle.loadString('CHANGELOG.md');
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.changelog),
        content: SizedBox(
          width: 480,
          // The introduction is for people reading the file itself.
          child: Markdown(
            data: changelog.substring(changelog.indexOf('\n## ')),
            shrinkWrap: true,
            padding: .zero,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsSection(
      title: l10n.about,
      children: [
        SettingsTile(
          leading: ClipRRect(
            borderRadius: .circular(5),
            child: Image.asset('assets/icon/icon.png', width: 24),
          ),
          title: l10n.appName,
          subtitle: l10n.versionAndBuild(AppInfo.version, AppInfo.buildNumber),
          onTap: _showChangelog,
        ),
        SettingsTile(
          leading: const Icon(Icons.system_update_rounded),
          title: l10n.checkForUpdate,
          subtitle: _outcome,
          isBusy: _isChecking,
          onTap: _checkForUpdate,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.update_rounded),
          title: Text(l10n.checkAutomatically),
          subtitle: Text(l10n.checkAutomaticallyHint),
          value: _updates.checksAutomatically,
          onChanged: (value) async {
            await _updates.setChecksAutomatically(value);
            if (mounted) setState(() {});
          },
        ),
        SettingsTile(
          leading: const Icon(Icons.code_rounded),
          title: l10n.sourceCode,
          subtitle: AppInfo.repository,
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: () => launchUrl(
            Uri.parse(AppInfo.repositoryUrl),
            mode: LaunchMode.externalApplication,
          ),
        ),
      ],
    );
  }
}
