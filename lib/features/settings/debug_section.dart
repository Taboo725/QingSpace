import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_clock.dart';
import '../../core/l10n.dart';
import 'settings_section.dart';

/// Lets the app believe it is another day. Forgotten when the app is closed.
class DebugSection extends StatelessWidget {
  const DebugSection({super.key});

  Future<void> _pickDate(BuildContext context, AppClock clock) async {
    final date = await showDatePicker(
      context: context,
      initialDate: clock.now,
      firstDate: DateTime(1970),
      lastDate: DateTime(2100),
    );
    if (date != null) clock.overrideDate = date;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final clock = context.watch<AppClock>();
    final date = clock.overrideDate;
    return SettingsSection(
      title: l10n.development,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.bug_report_outlined),
          title: Text(l10n.debugMode),
          subtitle: Text(l10n.debugModeHint),
          value: clock.isDebugging,
          onChanged: (value) => clock.isDebugging = value,
        ),
        if (clock.isDebugging)
          SettingsTile(
            leading: const Icon(Icons.edit_calendar_outlined),
            title: l10n.debugDate,
            subtitle: date == null ? l10n.debugDateReal : l10n.date(date),
            trailing: date == null
                ? const Icon(Icons.chevron_right_rounded)
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: l10n.clear,
                    onPressed: () => clock.overrideDate = null,
                  ),
            onTap: () => _pickDate(context, clock),
          ),
      ],
    );
  }
}
