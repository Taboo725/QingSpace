import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_clock.dart';
import '../../core/widgets/layout.dart';
import '../gallery/gallery_store.dart';
import '../moments/moment_store.dart';
import '../profile/couple_profile.dart';
import 'anniversaries.dart';
import 'countdown_card.dart';
import 'days_counter.dart';
import 'memories.dart';
import 'memory_card.dart';

/// The start page: days together, what is coming up, and a memory.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  @override
  void initState() {
    super.initState();
    context.read<MomentStore>().load();
    context.read<GalleryStore>().load();
  }

  Future<void> _refresh() => Future.wait([
    context.read<MomentStore>().refresh(),
    context.read<GalleryStore>().refresh(),
  ]);

  @override
  Widget build(BuildContext context) {
    final today = context.watch<AppClock>().now;
    final profile = context.watch<ProfileStore>().profile;
    final moments = context.watch<MomentStore>();
    final gallery = context.watch<GalleryStore>();
    final memories = [
      // Wait for both, or the memory would be swapped for another one as soon
      // as the second arrives.
      if (!moments.isPending && !gallery.isPending)
        ...memoriesFor(today, [...moments.items, ...gallery.items]),
    ];
    return RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ContentColumn(
          child: Padding(
            padding: const .fromLTRB(24, 0, 24, 32),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 24,
              children: [
                if (profile != null) ...[
                  DaysCounter(startDate: profile.startDate, today: today),
                  CountdownCard(
                    anniversaries: upcomingAnniversaries(profile, today),
                    today: today,
                  ),
                ],
                if (memories.isNotEmpty) MemoryCard(memories: memories),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
