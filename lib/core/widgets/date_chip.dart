import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_clock.dart';
import '../l10n.dart';

/// Shows [date] and lets the user pick another day; the time of day is kept.
class DateChip extends StatelessWidget {
  const DateChip({super.key, required this.date, required this.onChanged});

  final DateTime? date;
  final ValueChanged<DateTime> onChanged;

  Future<void> _pick(BuildContext context) async {
    final current = date ?? context.read<AppClock>().now;
    final day = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(1970),
      lastDate: DateTime(2100),
    );
    if (day == null) return;
    onChanged(
      day.copyWith(
        hour: current.hour,
        minute: current.minute,
        second: current.second,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ActionChip(
    avatar: const Icon(Icons.calendar_today_outlined, size: 16),
    label: Text(switch (date) {
      final date? => context.l10n.date(date),
      null => context.l10n.noDate,
    }),
    onPressed: () => _pick(context),
  );
}
