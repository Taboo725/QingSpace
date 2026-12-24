import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/appearance.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import 'settings_section.dart';

class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = context.watch<AppearanceStore>();
    return SettingsSection(
      title: l10n.appearance,
      children: [
        Padding(
          padding: const .all(20),
          child: Wrap(
            alignment: .spaceAround,
            spacing: 20,
            runSpacing: 16,
            children: [
              for (final palette in Palette.values)
                _Swatch(
                  color: palette.primary,
                  label: l10n.paletteName(palette.name),
                  isSelected: palette == store.palette,
                  onTap: () => store.palette = palette,
                ),
            ],
          ),
        ),
        SettingsChoice(
          icon: Icons.translate_rounded,
          title: l10n.language,
          options: {
            for (final language in Language.values)
              language: language.label ?? l10n.languageSystem,
          },
          selected: store.language,
          onSelected: (language) => store.language = language,
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: .circular(16),
    child: Padding(
      padding: const .all(6),
      child: Column(
        spacing: 8,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 44,
            height: 44,
            padding: .all(isSelected ? 4 : 0),
            decoration: BoxDecoration(
              shape: .circle,
              border: Border.all(
                color: isSelected ? color : Colors.transparent,
                width: 2,
              ),
            ),
            child: CircleAvatar(
              backgroundColor: color,
              foregroundColor: Colors.white,
              child: isSelected
                  ? const Icon(Icons.check_rounded, size: 20)
                  : null,
            ),
          ),
          Text(
            label,
            style: context.texts.bodySmall?.copyWith(
              color: isSelected ? color : null,
              fontWeight: isSelected ? .w700 : null,
            ),
          ),
        ],
      ),
    ),
  );
}
