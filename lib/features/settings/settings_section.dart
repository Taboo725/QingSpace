import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// A titled card of related settings, with lines between them.
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .only(top: 24),
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        Padding(
          padding: const .only(left: 4),
          child: Text(title, style: context.texts.labelSmall),
        ),
        Card(
          child: Column(
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const Divider(indent: 20, endIndent: 20),
                child,
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// A setting with a few options, all of them in view.
class SettingsChoice<T> extends StatelessWidget {
  const SettingsChoice({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// What there is to choose from, by what it is called.
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: switch (subtitle) {
          final subtitle? => Text(subtitle),
          null => null,
        },
      ),
      Padding(
        padding: const .fromLTRB(20, 0, 20, 16),
        child: SegmentedButton<T>(
          segments: [
            for (final MapEntry(key: value, value: label) in options.entries)
              ButtonSegment(value: value, label: Text(label)),
          ],
          selected: {selected},
          onSelectionChanged: (selection) => onSelected(selection.single),
        ),
      ),
    ],
  );
}

/// One setting: what it is, how it is set, and what happens on a tap.
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailing = const Icon(Icons.chevron_right_rounded),
    this.isBusy = false,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget trailing;

  /// Whether it is working on something, and cannot be tapped again yet.
  final bool isBusy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: leading,
    title: Text(title),
    subtitle: switch (subtitle) {
      final subtitle? => Text(subtitle),
      null => null,
    },
    trailing: isBusy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : IconTheme.merge(
            data: IconThemeData(color: context.colors.outline),
            child: trailing,
          ),
    onTap: isBusy ? null : onTap,
  );
}
