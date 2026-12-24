import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_clock.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/list_widgets.dart';
import '../../core/widgets/store_view.dart';
import 'moment.dart';
import 'moment_editor_page.dart';
import 'moment_store.dart';
import 'moment_tile.dart';

/// The moments on a timeline, month by month.
class MomentsPage extends StatefulWidget {
  const MomentsPage({super.key});

  @override
  State<MomentsPage> createState() => _MomentsPageState();
}

class _MomentsPageState extends State<MomentsPage> {
  bool _oldestFirst = false;

  /// The only day to show, if one has been chosen.
  DateTime? _day;

  List<Moment> _arrange(List<Moment> moments) {
    final day = _day;
    return [
      for (final moment in moments)
        if (day == null || moment.date.isSameDayAs(day)) moment,
    ]..sort(
      (a, b) =>
          _oldestFirst ? a.date.compareTo(b.date) : b.date.compareTo(a.date),
    );
  }

  Future<void> _pickDay() async {
    final today = context.read<AppClock>().now;
    final day = await showDatePicker(
      context: context,
      initialDate: _day ?? today,
      firstDate: DateTime(1970),
      lastDate: today,
    );
    if (day != null) setState(() => _day = day);
  }

  Future<void> _delete(Moment moment) async {
    final l10n = context.l10n;
    final confirmed = await context.confirm(
      title: l10n.deleteMomentTitle,
      message: l10n.deleteMomentMessage,
      action: l10n.delete,
    );
    if (!confirmed || !mounted) return;
    final store = context.read<MomentStore>();
    await context.attempt(() => store.remove(moment), isBlocking: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton(
      onPressed: () => MomentEditorPage.open(context),
      tooltip: context.l10n.newMoment,
      heroTag: null,
      child: const Icon(Icons.add_comment_rounded),
    ),
    body: ContentColumn(
      child: StoreView(
        store: context.read<MomentStore>(),
        emptyIcon: Icons.chat_bubble_outline_rounded,
        emptyMessage: context.l10n.noMoments,
        builder: _buildTimeline,
      ),
    ),
  );

  Widget _buildTimeline(BuildContext context, List<Moment> items) {
    final moments = _arrange(items);
    final months = <String, List<Moment>>{};
    for (final moment in moments) {
      months.putIfAbsent(context.l10n.month(moment.date), () => []).add(moment);
    }
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: _buildHeader(moments.length)),
        for (final MapEntry(key: label, value: moments) in months.entries)
          SliverMainAxisGroup(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _MonthHeader(label),
              ),
              SliverList.builder(
                itemCount: moments.length,
                itemBuilder: (context, index) {
                  final moment = moments[index];
                  return MomentTile(
                    moment: moment,
                    onEdit: () =>
                        MomentEditorPage.open(context, moment: moment),
                    onDelete: () => _delete(moment),
                  );
                },
              ),
            ],
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }

  Widget _buildHeader(int count) {
    final l10n = context.l10n;
    return ListHeader(
      summary: l10n.momentCount(count),
      actions: [
        if (_day case final day?)
          InputChip(
            label: Text(l10n.date(day)),
            onPressed: _pickDay,
            onDeleted: () => setState(() => _day = null),
          )
        else
          IconButton(
            icon: const Icon(Icons.calendar_today_outlined, size: 20),
            tooltip: l10n.filterByDay,
            onPressed: _pickDay,
          ),
        IconButton(
          icon: Icon(
            _oldestFirst
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: 20,
          ),
          tooltip: _oldestFirst ? l10n.oldestFirst : l10n.newestFirst,
          onPressed: () => setState(() => _oldestFirst = !_oldestFirst),
        ),
      ],
    );
  }
}

/// The name of a month, which stays at the top while its moments scroll by.
class _MonthHeader extends SliverPersistentHeaderDelegate {
  const _MonthHeader(this.label);

  final String label;

  @override
  double get minExtent => 56;

  @override
  double get maxExtent => 56;

  @override
  bool shouldRebuild(_MonthHeader oldDelegate) => oldDelegate.label != label;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool _) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    // Scrolled past its own place: moments are passing underneath.
    final isStuck = shrinkOffset > 0;
    return Container(
      height: maxExtent,
      decoration: BoxDecoration(
        gradient: isStuck
            ? LinearGradient(
                begin: .topCenter,
                end: .bottomCenter,
                stops: const [0.6, 1],
                colors: [background, background.withValues(alpha: 0)],
              )
            : null,
      ),
      padding: const .symmetric(horizontal: 16),
      child: Row(
        spacing: 12,
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              color: context.colors.primary,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const .symmetric(horizontal: 14, vertical: 6),
              child: Text(
                label,
                style: context.texts.titleSmall?.copyWith(
                  fontWeight: .w700,
                  color: context.colors.onPrimary,
                ),
              ),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}
