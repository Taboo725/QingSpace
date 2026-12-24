import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/photo_viewer.dart';
import 'memories.dart';

/// Brings one of the [memories] back, and another one on request.
class MemoryCard extends StatefulWidget {
  const MemoryCard({super.key, required this.memories});

  /// What to choose from; must not be empty.
  final List<Memory> memories;

  @override
  State<MemoryCard> createState() => _MemoryCardState();
}

class _MemoryCardState extends State<MemoryCard> {
  /// Held on to, so that the memory stays the same while the page rebuilds.
  double _pick = Random().nextDouble();

  @override
  Widget build(BuildContext context) {
    final memories = widget.memories;
    final memory = memories[(_pick * memories.length).floor()];
    final l10n = context.l10n;
    return Card(
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Padding(
            padding: const .fromLTRB(24, 8, 8, 8),
            child: Row(
              spacing: 8,
              children: [
                Icon(
                  memory.isOnThisDay
                      ? Icons.event_repeat_rounded
                      : Icons.history_rounded,
                  size: 16,
                  color: context.colors.primary,
                ),
                Expanded(
                  child: Text(
                    memory.isOnThisDay ? l10n.onThisDay : l10n.memoryLane,
                    style: context.texts.labelSmall,
                  ),
                ),
                if (memory.record.date case final date?)
                  Text(l10n.date(date), style: context.texts.bodySmall),
                IconButton(
                  icon: const Icon(Icons.shuffle_rounded, size: 18),
                  tooltip: l10n.anotherMemory,
                  color: context.colors.outline,
                  onPressed: memories.length > 1
                      ? () => setState(() => _pick = Random().nextDouble())
                      : null,
                ),
              ],
            ),
          ),
          if (memory.record.photo case final photo?)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 480),
              child: ViewablePhoto(
                photo,
                key: ValueKey(photo),
                caption: memory.text,
              ),
            ),
          if (memory.text.isNotEmpty)
            Padding(
              padding: const .fromLTRB(24, 16, 24, 20),
              child: Text(
                memory.text,
                maxLines: 4,
                overflow: .ellipsis,
                style: context.texts.bodyLarge,
              ),
            ),
        ],
      ),
    );
  }
}
