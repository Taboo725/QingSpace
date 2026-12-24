import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/repo/content_repository.dart';
import '../../core/repo/repo_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feedback.dart';
import 'repo_config_page.dart';
import 'settings_section.dart';

/// Where the content is kept, and which copy of it to read.
class DataSourceSection extends StatelessWidget {
  const DataSourceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final repo = context.watch<ContentRepository>();
    return SettingsSection(
      title: l10n.dataSources,
      children: [
        _HostTile(
          name: 'GitHub',
          icon: 'assets/brands/github.png',
          description: l10n.githubDescription,
          tokenPage: 'https://github.com/settings/tokens',
          config: repo.github,
          onSave: repo.configureGitHub,
          onCheck: repo.checkGitHub,
        ),
        _HostTile(
          name: 'Gitee',
          icon: 'assets/brands/gitee.png',
          description: l10n.giteeDescription,
          tokenPage: 'https://gitee.com/profile/personal_access_tokens',
          config: repo.gitee,
          onSave: repo.configureGitee,
          onCheck: repo.checkGitee,
        ),
        // With a single copy there is nothing to choose or compare.
        if (repo.github.isComplete && repo.gitee.isComplete) ...[
          _SourcePicker(repo),
          _MirrorTile(repo),
        ],
      ],
    );
  }
}

class _HostTile extends StatelessWidget {
  const _HostTile({
    required this.name,
    required this.icon,
    required this.description,
    required this.tokenPage,
    required this.config,
    required this.onSave,
    required this.onCheck,
  });

  final String name;
  final String icon;
  final String description;
  final String tokenPage;
  final RepoConfig config;
  final Future<void> Function(RepoConfig config) onSave;
  final Future<void> Function() onCheck;

  Future<void> _edit(BuildContext context) async {
    final config = await Navigator.push(
      context,
      MaterialPageRoute<RepoConfig>(
        builder: (_) => RepoConfigPage(
          title: name,
          tokenPage: tokenPage,
          config: this.config,
        ),
      ),
    );
    if (config == null) return;
    await onSave(config);
    if (!config.isComplete || !context.mounted) return;
    // Say right away whether it works, not when the first page stays empty.
    final isConnected = await context.attempt(onCheck);
    if (isConnected && context.mounted) {
      context.notify(context.l10n.connected(name));
    }
  }

  @override
  Widget build(BuildContext context) => SettingsTile(
    leading: ImageIcon(AssetImage(icon)),
    title: name,
    subtitle: config.isComplete
        ? '${config.owner}/${config.name}'
        : description,
    onTap: () => _edit(context),
  );
}

class _SourcePicker extends StatelessWidget {
  const _SourcePicker(this.repo);

  final ContentRepository repo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.swap_horiz_rounded),
          title: Text(l10n.readFrom),
          subtitle: Text(l10n.readingFrom(repo.active.label)),
        ),
        Padding(
          padding: const .fromLTRB(20, 0, 20, 16),
          child: SegmentedButton<ReadSource>(
            segments: [
              const ButtonSegment(value: .github, label: Text('GitHub')),
              ButtonSegment(value: .auto, label: Text(l10n.fastest)),
              const ButtonSegment(value: .gitee, label: Text('Gitee')),
            ],
            selected: {repo.source},
            onSelectionChanged: (selection) => repo.setSource(selection.single),
          ),
        ),
      ],
    );
  }
}

/// Tells whether the mirror has caught up with GitHub, when asked to.
class _MirrorTile extends StatefulWidget {
  const _MirrorTile(this.repo);

  final ContentRepository repo;

  @override
  State<_MirrorTile> createState() => _MirrorTileState();
}

class _MirrorTileState extends State<_MirrorTile> {
  bool _isChecking = false;
  ({String? github, String? gitee})? _heads;

  Future<void> _check() async {
    setState(() => _isChecking = true);
    final heads = await widget.repo.compareHeads();
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      _heads = heads;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final (color, icon, message) = switch (_heads) {
      null => (null, Icons.sync_rounded, l10n.mirrorUnchecked),
      (github: null, gitee: _) => (
        colors.error,
        Icons.sync_problem_rounded,
        l10n.hostUnreachable('GitHub'),
      ),
      (github: _, gitee: null) => (
        colors.error,
        Icons.sync_problem_rounded,
        l10n.hostUnreachable('Gitee'),
      ),
      (:final github, :final gitee) when github == gitee => (
        colors.primary,
        Icons.check_circle_outline_rounded,
        l10n.mirrorSynced,
      ),
      _ => (colors.outline, Icons.update_rounded, l10n.mirrorBehind),
    };
    return SettingsTile(
      leading: Icon(icon, color: color),
      title: l10n.mirror,
      subtitle: message,
      trailing: const Icon(Icons.refresh_rounded),
      isBusy: _isChecking,
      onTap: _check,
    );
  }
}
