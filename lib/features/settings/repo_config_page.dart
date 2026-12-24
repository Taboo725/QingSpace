import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n.dart';
import '../../core/repo/repo_config.dart';
import '../../core/widgets/editor_scaffold.dart';
import '../../core/widgets/layout.dart';

/// Edits how to reach a repository. Closes with the new [RepoConfig].
class RepoConfigPage extends StatefulWidget {
  const RepoConfigPage({
    super.key,
    required this.title,
    required this.tokenPage,
    required this.config,
  });

  final String title;

  /// Where to go to create an access token.
  final String tokenPage;
  final RepoConfig config;

  @override
  State<RepoConfigPage> createState() => _RepoConfigPageState();
}

class _RepoConfigPageState extends State<RepoConfigPage> {
  late final _token = TextEditingController(text: widget.config.token);
  late final _owner = TextEditingController(text: widget.config.owner);
  late final _name = TextEditingController(text: widget.config.name);
  late final _branch = TextEditingController(text: widget.config.branch);
  late final _fields = [_token, _owner, _name, _branch];
  bool _isTokenVisible = false;

  RepoConfig get _config => RepoConfig(
    token: _token.text.trim(),
    owner: _owner.text.trim(),
    name: _name.text.trim(),
    branch: switch (_branch.text.trim()) {
      '' => RepoConfig.defaultBranch,
      final branch => branch,
    },
  );

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return EditorScaffold(
      title: widget.title,
      saveLabel: l10n.save,
      changes: Listenable.merge(_fields),
      hasChanges: () => _config != widget.config,
      onSave: () async => _config,
      child: ContentColumn(
        maxWidth: 520,
        child: ListView(
          padding: const .fromLTRB(24, 16, 24, 32),
          children: [
            Column(
              crossAxisAlignment: .stretch,
              spacing: 16,
              children: [
                TextField(
                  controller: _token,
                  obscureText: !_isTokenVisible,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: l10n.accessToken,
                    helperText: l10n.accessTokenHelp,
                    helperMaxLines: 3,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isTokenVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      tooltip: l10n.showToken,
                      onPressed: () =>
                          setState(() => _isTokenVisible = !_isTokenVisible),
                    ),
                  ),
                ),
                TextField(
                  controller: _owner,
                  autocorrect: false,
                  decoration: InputDecoration(labelText: l10n.repoOwner),
                ),
                TextField(
                  controller: _name,
                  autocorrect: false,
                  decoration: InputDecoration(labelText: l10n.repoName),
                ),
                TextField(
                  controller: _branch,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: l10n.repoBranch,
                    hintText: RepoConfig.defaultBranch,
                  ),
                ),
                Row(
                  mainAxisAlignment: .spaceBetween,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: Text(l10n.createToken),
                      onPressed: () => launchUrl(
                        Uri.parse(widget.tokenPage),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        for (final field in _fields) {
                          field.clear();
                        }
                      },
                      child: Text(l10n.clear),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
