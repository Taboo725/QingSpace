import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/widgets/layout.dart';
import '../profile/couple_profile.dart';
import '../profile/profile_page.dart';
import 'about_section.dart';
import 'appearance_section.dart';
import 'data_source_section.dart';
import 'debug_section.dart';
import 'settings_section.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.settings)),
    body: ContentColumn(
      child: ListView(
        padding: const .fromLTRB(20, 0, 20, 40),
        children: const [
          _ProfileSection(),
          DataSourceSection(),
          AppearanceSection(),
          AboutSection(),
          DebugSection(),
        ],
      ),
    ),
  );
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profile = context.watch<ProfileStore>().profile;
    final names = [?profile?.me.name, ?profile?.partner.name]..remove('');
    return SettingsSection(
      title: l10n.profile,
      children: [
        SettingsTile(
          leading: const Icon(Icons.favorite_outline_rounded),
          title: names.isEmpty ? l10n.profile : names.join('  ·  '),
          subtitle: switch (profile?.startDate) {
            final date? => l10n.since(l10n.date(date)),
            null => null,
          },
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<bool>(builder: (_) => const ProfilePage()),
          ),
        ),
      ],
    );
  }
}
